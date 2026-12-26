/**
 * Zero-backend local persistence using IndexedDB (with localStorage fallback).
 * Keeps all comparison history & preferences strictly on the user's device.
 */
import { DEFAULT_POLICY } from './presets.js';

const SETTINGS_KEY = 'dytava_settings_v2';
const FALLBACK_HISTORY_KEY = 'dytava_history_v2';
const DELETION_KEY = 'dytava_last_deletion_v2';
const DB_NAME = 'dytava_local_db';
const DB_VERSION = 1;
const STORE_SESSIONS = 'sessions';
const RETENTION_MS = 7 * 24 * 60 * 60 * 1000;
const MAX_SNAPSHOT_BYTES = 4 * 1024 * 1024;
const MAX_SESSIONS = 40;

export const DEFAULT_SETTINGS = Object.freeze({
  lang: 'vi',
  theme: 'light', // 'light' | 'dark' | 'system'
  defaultMode: 'ORDERED_SEQUENCE',
  autoSaveHistory: true,
  policy: { ...DEFAULT_POLICY }
});

function safeReadLS(key, fallback = null) {
  try {
    const raw = localStorage.getItem(key);
    return raw ? JSON.parse(raw) : fallback;
  } catch {
    return fallback;
  }
}

function safeWriteLS(key, value) {
  try {
    localStorage.setItem(key, JSON.stringify(value));
    return true;
  } catch {
    return false;
  }
}

export function loadSettings() {
  const saved = safeReadLS(SETTINGS_KEY, null);
  const legacyTheme = (() => {
    try { return localStorage.getItem('dytava_theme'); } catch { return null; }
  })();
  const base = {
    ...DEFAULT_SETTINGS,
    policy: { ...DEFAULT_POLICY }
  };
  if (legacyTheme === 'dark' || legacyTheme === 'light') {
    base.theme = legacyTheme;
  }
  if (!saved || typeof saved !== 'object') return base;
  return {
    lang: saved.lang === 'en' ? 'en' : 'vi',
    theme: ['light', 'dark', 'system'].includes(saved.theme) ? saved.theme : base.theme,
    defaultMode: ['ORDERED_SEQUENCE', 'KEY', 'POSITIONAL'].includes(saved.defaultMode) ? saved.defaultMode : 'ORDERED_SEQUENCE',
    autoSaveHistory: saved.autoSaveHistory !== false,
    policy: {
      ...DEFAULT_POLICY,
      ...(saved.policy && typeof saved.policy === 'object' ? saved.policy : {})
    }
  };
}

export function saveSettings(settings) {
  safeWriteLS(SETTINGS_KEY, settings);
  try {
    localStorage.setItem('dytava_theme', settings.theme === 'dark' ? 'dark' : 'light');
  } catch { /* ignore */ }
}

export function getLastDeletion() {
  return safeReadLS(DELETION_KEY, null);
}

function setLastDeletion(session) {
  if (!session) return;
  safeWriteLS(DELETION_KEY, {
    labelA: session.labelA,
    labelB: session.labelB,
    deletedAt: Date.now()
  });
}

function openDB() {
  return new Promise((resolve, reject) => {
    if (typeof indexedDB === 'undefined') {
      reject(new Error('IndexedDB unavailable'));
      return;
    }
    const req = indexedDB.open(DB_NAME, DB_VERSION);
    req.onupgradeneeded = () => {
      const db = req.result;
      if (!db.objectStoreNames.contains(STORE_SESSIONS)) {
        const store = db.createObjectStore(STORE_SESSIONS, { keyPath: 'id' });
        store.createIndex('createdAt', 'createdAt', { unique: false });
      }
    };
    req.onsuccess = () => resolve(req.result);
    req.onerror = () => reject(req.error || new Error('IndexedDB open failed'));
  });
}

function approxSize(obj) {
  try {
    return new Blob([JSON.stringify(obj)]).size;
  } catch {
    return 0;
  }
}

export class LocalHistoryStore {
  constructor() {
    this._dbPromise = null;
  }

  async _db() {
    if (!this._dbPromise) {
      this._dbPromise = openDB().catch(() => null);
    }
    return this._dbPromise;
  }

  async list() {
    const db = await this._db();
    let rows = [];
    if (db) {
      rows = await new Promise((resolve) => {
        try {
          const tx = db.transaction(STORE_SESSIONS, 'readonly');
          const req = tx.objectStore(STORE_SESSIONS).getAll();
          req.onsuccess = () => resolve(Array.isArray(req.result) ? req.result : []);
          req.onerror = () => resolve([]);
        } catch {
          resolve([]);
        }
      });
    } else {
      rows = safeReadLS(FALLBACK_HISTORY_KEY, []);
    }
    const now = Date.now();
    const expired = rows.filter((r) => r.expiresAt && r.expiresAt < now);
    if (expired.length) {
      for (const item of expired) {
        await this.remove(item.id, false);
      }
    }
    return rows
      .filter((r) => !r.expiresAt || r.expiresAt >= now)
      .sort((a, b) => (b.createdAt || 0) - (a.createdAt || 0))
      .map(({ snapshot, ...summary }) => ({
        ...summary,
        hasSnapshot: Boolean(snapshot)
      }));
  }

  async get(id) {
    const db = await this._db();
    if (db) {
      return new Promise((resolve) => {
        try {
          const tx = db.transaction(STORE_SESSIONS, 'readonly');
          const req = tx.objectStore(STORE_SESSIONS).get(id);
          req.onsuccess = () => resolve(req.result || null);
          req.onerror = () => resolve(null);
        } catch {
          resolve(null);
        }
      });
    }
    const rows = safeReadLS(FALLBACK_HISTORY_KEY, []);
    return rows.find((r) => r.id === id) || null;
  }

  async save({ id, labelA, labelB, formatA, formatB, summary, durationMs, alignmentMode, keyColumn, policy, snapshot }) {
    const now = Date.now();
    let storedSnapshot = null;
    let redacted = false;
    let sizeBytes = 0;

    if (snapshot) {
      const bytes = approxSize(snapshot);
      if (bytes <= MAX_SNAPSHOT_BYTES) {
        storedSnapshot = snapshot;
        sizeBytes = bytes;
      } else {
        redacted = true;
      }
    }

    const record = {
      id: id || crypto.randomUUID(),
      labelA: String(labelA || 'File A'),
      labelB: String(labelB || 'File B'),
      formatA: String(formatA || 'xlsx'),
      formatB: String(formatB || 'xlsx'),
      summary: {
        total_cells_checked: summary?.total_cells_checked ?? 0,
        exact: summary?.exact ?? 0,
        equivalent: summary?.equivalent ?? 0,
        different: summary?.different ?? 0,
        unresolved: summary?.unresolved ?? 0,
        added_rows: summary?.added_rows ?? 0,
        removed_rows: summary?.removed_rows ?? 0
      },
      durationMs: durationMs ?? 0,
      alignmentMode: alignmentMode || 'ORDERED_SEQUENCE',
      keyColumn: keyColumn || null,
      policy: policy || DEFAULT_POLICY,
      createdAt: now,
      expiresAt: now + RETENTION_MS,
      redacted,
      hasSnapshot: Boolean(storedSnapshot),
      sizeBytes: sizeBytes || 512,
      snapshot: storedSnapshot
    };

    const db = await this._db();
    if (db) {
      await new Promise((resolve) => {
        try {
          const tx = db.transaction(STORE_SESSIONS, 'readwrite');
          tx.objectStore(STORE_SESSIONS).put(record);
          tx.oncomplete = () => resolve();
          tx.onerror = () => resolve();
        } catch {
          resolve();
        }
      });
      await this._enforceLimit(db);
    } else {
      const rows = safeReadLS(FALLBACK_HISTORY_KEY, []);
      const light = { ...record, snapshot: null, hasSnapshot: false, redacted: true };
      const next = [light, ...rows.filter((r) => r.id !== light.id)].slice(0, MAX_SESSIONS);
      safeWriteLS(FALLBACK_HISTORY_KEY, next);
    }
    return record;
  }

  async _enforceLimit(db) {
    const all = await this.list();
    if (all.length <= MAX_SESSIONS) return;
    const toRemove = all.slice(MAX_SESSIONS);
    for (const item of toRemove) {
      await this.remove(item.id, false);
    }
  }

  async extend(id) {
    const existing = await this.get(id);
    if (!existing) return false;
    const updated = {
      ...existing,
      expiresAt: Math.max(Date.now(), existing.expiresAt || Date.now()) + RETENTION_MS
    };
    const db = await this._db();
    if (db) {
      await new Promise((resolve) => {
        try {
          const tx = db.transaction(STORE_SESSIONS, 'readwrite');
          tx.objectStore(STORE_SESSIONS).put(updated);
          tx.oncomplete = () => resolve();
          tx.onerror = () => resolve();
        } catch {
          resolve();
        }
      });
      return true;
    }
    const rows = safeReadLS(FALLBACK_HISTORY_KEY, []);
    const next = rows.map((r) => (r.id === id ? updated : r));
    return safeWriteLS(FALLBACK_HISTORY_KEY, next);
  }

  async remove(id, recordDeletion = true) {
    if (recordDeletion) {
      const item = await this.get(id);
      if (item) setLastDeletion(item);
    }
    const db = await this._db();
    if (db) {
      await new Promise((resolve) => {
        try {
          const tx = db.transaction(STORE_SESSIONS, 'readwrite');
          tx.objectStore(STORE_SESSIONS).delete(id);
          tx.oncomplete = () => resolve();
          tx.onerror = () => resolve();
        } catch {
          resolve();
        }
      });
      return;
    }
    const rows = safeReadLS(FALLBACK_HISTORY_KEY, []);
    safeWriteLS(FALLBACK_HISTORY_KEY, rows.filter((r) => r.id !== id));
  }

  async clearAll() {
    const db = await this._db();
    if (db) {
      await new Promise((resolve) => {
        try {
          const tx = db.transaction(STORE_SESSIONS, 'readwrite');
          tx.objectStore(STORE_SESSIONS).clear();
          tx.oncomplete = () => resolve();
          tx.onerror = () => resolve();
        } catch {
          resolve();
        }
      });
    }
    try {
      localStorage.removeItem(FALLBACK_HISTORY_KEY);
      localStorage.removeItem(DELETION_KEY);
    } catch { /* ignore */ }
  }

  async getUsageBytes() {
    let total = 0;
    try {
      for (let i = 0; i < localStorage.length; i++) {
        const k = localStorage.key(i);
        if (k && k.startsWith('dytava_')) {
          total += (localStorage.getItem(k) || '').length * 2;
        }
      }
    } catch { /* ignore */ }
    const db = await this._db();
    if (db) {
      const rows = await new Promise((resolve) => {
        try {
          const tx = db.transaction(STORE_SESSIONS, 'readonly');
          const req = tx.objectStore(STORE_SESSIONS).getAll();
          req.onsuccess = () => resolve(Array.isArray(req.result) ? req.result : []);
          req.onerror = () => resolve([]);
        } catch {
          resolve([]);
        }
      });
      for (const r of rows) {
        total += r.sizeBytes || 512;
      }
    }
    return total;
  }
}
