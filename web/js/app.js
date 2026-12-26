/**
 * Dytava — Zero-Backend Static Web App (Senior Precision Workspace)
 * Collapsible session bar, resizable split pane, unified inline diff,
 * docked side inspector drawer, minimap rail, sync hover, changes-only filter.
 */
import Papa from 'papaparse';
import { CompareEngine } from './compare-engine.js';
import { describeSheet, mapSheets } from './sheet-mapping.js';
import { SAMPLE_DATASETS } from './sample-data.js';
import { ComparisonWorker } from './worker-client.js';
import { escapeHtml as e, download } from './api.js';
import { createTranslator, formatRelativeDate, formatBytes } from './i18n.js';
import { DEFAULT_POLICY, RULE_PRESETS, findPreset, matchPresetId } from './presets.js';
import {
  LocalHistoryStore,
  loadSettings,
  saveSettings,
  getLastDeletion
} from './storage.js';

const GRID_PAGE_SIZE = 100;
const LIST_PAGE_SIZE = 25;
const HISTORY_PAGE_SIZE = 10;
const MAX_MERGED_PDF_ROWS = 600;

class DytavaApp {
  constructor() {
    this.settings = loadSettings();
    this.t = createTranslator(this.settings.lang);
    this.historyStore = new LocalHistoryStore();
    this.worker = new ComparisonWorker();

    this.routeName = 'home';
    this.fileA = null;
    this.fileB = null;
    this.rawFiles = { A: null, B: null };
    this.parseRev = { A: 0, B: 0 };
    this.runRev = 0;
    this.busyCount = 0;

    this.policy = { ...this.settings.policy };
    this.alignmentMode = this.settings.defaultMode || 'ORDERED_SEQUENCE';
    this.keyColumn = '';
    this.direction = 'A_TO_B';
    this.sheetOverrides = [];
    this.columnMappings = null;

    this.result = null;
    this.activeSessionId = null;
    this.activeResultRedacted = false;
    this.sheetPairView = 'ALL';
    this.activeFilter = 'ALL';
    this.changesOnly = false;
    this.density = 'comfortable'; // 'comfortable' | 'compact'
    this.viewMode = 'grid'; // 'grid' | 'unified' | 'list'
    this.sourcesCollapsed = false;
    this.searchQuery = '';
    this.gridPage = 0;
    this.listPage = 0;
    this.historyPage = 1;
    this.gridZoom = 1;
    this.splitRatio = 0.5;
    this.diffLocations = [];
    this.diffCursor = -1;
    this.focusedCoord = null;
    this.inspectList = [];
    this.inspectCursor = -1;
    this.inspectRawValues = { a: '', b: '' };
    this.modalOpener = null;
    this.confirmAction = null;

    this.init();
  }

  async init() {
    this.applyTheme();
    this.applyTranslations();
    this.bindGlobalEvents();
    this.bindHomeEvents();
    this.bindCompareEvents();
    this.bindSplitResizer();
    this.bindModalEvents();
    this.bindPresetsEvents();
    this.bindSettingsEvents();
    this.populatePresetSelect();
    this.syncPolicyControlsFromState();
    this.updateSourcesUI();
    this.updateConfigUI();
    this.renderPresetsView();

    window.addEventListener('hashchange', () => this.onRoute());
    this.onRoute();
  }

  // ---------- Theme & i18n ----------
  applyTheme() {
    const mode = this.settings.theme;
    const isDark = mode === 'dark' || (mode === 'system' && window.matchMedia?.('(prefers-color-scheme: dark)').matches);
    document.body.classList.toggle('dark', isDark);
    document.documentElement.dataset.theme = isDark ? 'dark' : 'light';
    const meta = document.querySelector('meta[name="theme-color"]');
    if (meta) meta.setAttribute('content', isDark ? '#0F1A1C' : '#107C41');
    const toggle = document.getElementById('btn-theme-toggle');
    if (toggle) {
      const label = isDark ? this.t('themeToggleLight') : this.t('themeToggleDark');
      toggle.title = label;
      toggle.setAttribute('aria-label', label);
    }
    const sel = document.getElementById('set-theme');
    if (sel) sel.value = mode;
  }

  applyTranslations() {
    this.t = createTranslator(this.settings.lang);
    document.documentElement.lang = this.settings.lang;
    document.title = this.settings.lang === 'en' ? 'Dytava — Spreadsheet Compare' : 'Dytava — So sánh bảng tính';
    const langBtn = document.getElementById('btn-lang-toggle');
    if (langBtn) langBtn.textContent = this.settings.lang.toUpperCase();

    document.querySelectorAll('[data-i18n]').forEach((el) => {
      const value = this.t(el.dataset.i18n);
      if (typeof value === 'string') el.textContent = value;
    });

    const homeTitle = document.getElementById('home-title');
    if (homeTitle) homeTitle.innerHTML = e(this.t('homeTitle')).replace(/\n/g, '<br>');

    const setAttr = (id, attr, key) => {
      const el = document.getElementById(id);
      if (el) el.setAttribute(attr, this.t(key));
    };
    const search = document.getElementById('results-search');
    if (search) search.placeholder = this.t('searchPlaceholder');

    setAttr('btn-diff-prev', 'title', 'diffPrev');
    setAttr('btn-diff-prev', 'aria-label', 'diffPrev');
    setAttr('btn-diff-next', 'title', 'diffNext');
    setAttr('btn-diff-next', 'aria-label', 'diffNext');
    setAttr('btn-zoom-out', 'aria-label', 'zoomOut');
    setAttr('btn-zoom-in', 'aria-label', 'zoomIn');
    setAttr('btn-fullscreen', 'title', 'fullscreenEnter');
    setAttr('btn-fullscreen', 'aria-label', 'fullscreenEnter');
    setAttr('dropzone-a', 'aria-label', 'fileALabel');
    setAttr('dropzone-b', 'aria-label', 'fileBLabel');
    setAttr('sample-dataset-select', 'aria-label', 'homeSamplesLabel');
    setAttr('btn-swap-files', 'title', 'swapFiles');
    setAttr('btn-swap-files', 'aria-label', 'swapFiles');
    setAttr('btn-session-swap', 'title', 'swapFiles');
    setAttr('btn-session-swap', 'aria-label', 'swapFiles');
    setAttr('btn-direction-toggle', 'title', 'directionLabel');
    setAttr('btn-header-apk', 'title', 'downloadApkTitle');
    setAttr('btn-home-apk', 'title', 'downloadApkTitle');
    setAttr('summary-strip', 'aria-label', 'filterGroupAria');
    setAttr('view-mode-group', 'aria-label', 'viewGroupAria');
    setAttr('diff-minimap', 'aria-label', 'minimapAria');
    setAttr('split-resizer', 'aria-label', 'resizePaneAria');
    setAttr('inspector-drawer', 'aria-label', 'detailTitle');
    setAttr('insp-prev', 'title', 'diffPrev');
    setAttr('insp-prev', 'aria-label', 'diffPrev');
    setAttr('insp-next', 'title', 'diffNext');
    setAttr('insp-next', 'aria-label', 'diffNext');
    setAttr('insp-close', 'aria-label', 'btnClose');

    const densityBtn = document.getElementById('btn-density-toggle');
    if (densityBtn) densityBtn.textContent = this.density === 'compact' ? this.t('densityCompact') : this.t('densityComfortable');

    const themeBtn = document.getElementById('btn-theme-toggle');
    if (themeBtn) {
      const isDark = document.body.classList.contains('dark');
      const label = isDark ? this.t('themeToggleLight') : this.t('themeToggleDark');
      themeBtn.title = label;
      themeBtn.setAttribute('aria-label', label);
    }

    this.populatePresetSelect();
    this.populateKeyColumnOptions();
    this.updateConfigUI();
    this.updateSourcesUI();
    this.updateSessionBarUI();
    this.renderPresetsView();
    if (this.routeName === 'home') this.renderHomeRecent();
    if (this.routeName === 'history') this.renderHistoryView();
    if (this.routeName === 'settings') this.renderSettingsView();
    if (this.result) {
      this.updateSummaryUI();
      this.renderResults();
      const drawer = document.getElementById('inspector-drawer');
      if (drawer && !drawer.hidden && this.inspectCursor >= 0 && this.inspectList[this.inspectCursor]) {
        const cur = this.inspectList[this.inspectCursor];
        this.renderInspectorContent(cur.field, cur.row, cur.cmp);
      }
    }
  }

  // ---------- Routing ----------
  onRoute() {
    const hash = location.hash || '#/';
    let next = 'home';
    if (hash.startsWith('#/compare') || hash.startsWith('#/results')) next = 'compare';
    else if (hash.startsWith('#/history')) next = 'history';
    else if (hash.startsWith('#/presets')) next = 'presets';
    else if (hash.startsWith('#/settings')) next = 'settings';
    this.routeName = next;

    for (const view of ['home', 'compare', 'history', 'presets', 'settings']) {
      const el = document.getElementById(`view-${view}`);
      if (el) el.hidden = view !== next;
    }
    document.querySelectorAll('.nav-link').forEach((link) => {
      link.classList.toggle('active', link.dataset.nav === next);
    });
    if (next !== 'compare') document.body.classList.remove('workspace-fullscreen');
    if (next === 'home') this.renderHomeRecent();
    if (next === 'history') this.renderHistoryView();
    if (next === 'presets') this.renderPresetsView();
    if (next === 'settings') this.renderSettingsView();
  }

  // ---------- Global Events ----------
  bindGlobalEvents() {
    document.getElementById('btn-theme-toggle').onclick = () => {
      this.settings.theme = document.body.classList.contains('dark') ? 'light' : 'dark';
      saveSettings(this.settings);
      this.applyTheme();
    };
    document.getElementById('btn-lang-toggle').onclick = () => {
      this.settings.lang = this.settings.lang === 'vi' ? 'en' : 'vi';
      saveSettings(this.settings);
      this.applyTranslations();
    };
    window.matchMedia?.('(prefers-color-scheme: dark)').addEventListener('change', () => {
      if (this.settings.theme === 'system') this.applyTheme();
    });

    document.addEventListener('keydown', (event) => {
      const openModal = document.querySelector('.modal-overlay.open');
      const drawerOpen = !document.getElementById('inspector-drawer').hidden;
      if (event.key === 'Escape') {
        if (openModal) this.closeModals();
        else if (drawerOpen) this.closeInspector();
        else if (document.body.classList.contains('workspace-fullscreen')) document.body.classList.remove('workspace-fullscreen');
        return;
      }
      if (openModal) return;
      if (['INPUT', 'SELECT', 'TEXTAREA'].includes(document.activeElement?.tagName)) return;

      if (this.routeName === 'compare' && this.result) {
        if (event.key === 'ArrowLeft' && drawerOpen) {
          event.preventDefault();
          this.stepInspector(-1);
        } else if (event.key === 'ArrowRight' && drawerOpen) {
          event.preventDefault();
          this.stepInspector(1);
        } else if (event.key === 'F8' || event.key === 'n') {
          event.preventDefault();
          this.jumpToDiff(this.diffCursor + (event.shiftKey ? -1 : 1));
        } else if (event.key === 'p') {
          event.preventDefault();
          this.jumpToDiff(this.diffCursor - 1);
        }
      }
    });
  }

  // ---------- Resizable Split Pane ----------
  bindSplitResizer() {
    const resizer = document.getElementById('split-resizer');
    const wrapper = document.getElementById('grid-view-container');
    if (!resizer || !wrapper) return;

    const applySplit = (ratio) => {
      this.splitRatio = Math.max(0.22, Math.min(0.78, ratio));
      wrapper.style.setProperty('--split-a', `${(this.splitRatio * 100).toFixed(2)}%`);
      wrapper.style.setProperty('--split-b', '1fr');
    };

    resizer.ondblclick = () => applySplit(0.5);
    resizer.onpointerdown = (ev) => {
      ev.preventDefault();
      document.body.classList.add('is-resizing');
      const rect = wrapper.getBoundingClientRect();
      const onMove = (moveEv) => {
        const next = (moveEv.clientX - rect.left) / rect.width;
        applySplit(next);
      };
      const onUp = () => {
        document.body.classList.remove('is-resizing');
        window.removeEventListener('pointermove', onMove);
        window.removeEventListener('pointerup', onUp);
      };
      window.addEventListener('pointermove', onMove);
      window.addEventListener('pointerup', onUp);
    };
  }

  // ---------- Modals & Inspector ----------
  bindModalEvents() {
    document.querySelectorAll('.modal-overlay').forEach((overlay) => {
      overlay.addEventListener('click', (event) => {
        if (event.target === overlay || event.target.closest('.btn-close-modal')) this.closeModals();
      });
    });

    document.getElementById('btn-confirm-ok').onclick = async () => {
      const fn = this.confirmAction;
      this.confirmAction = null;
      this.closeModals();
      if (typeof fn === 'function') await fn();
    };

    document.getElementById('insp-close').onclick = () => this.closeInspector();
    document.getElementById('insp-prev').onclick = () => this.stepInspector(-1);
    document.getElementById('insp-next').onclick = () => this.stepInspector(1);
    document.getElementById('insp-copy-a').onclick = () => this.copyText(this.inspectRawValues.a, 'insp-copy-a');
    document.getElementById('insp-copy-b').onclick = () => this.copyText(this.inspectRawValues.b, 'insp-copy-b');

    // Rules modal
    document.getElementById('btn-rules-reset').onclick = () => {
      this.policy = { ...DEFAULT_POLICY };
      this.syncPolicyControlsFromState();
    };
    document.getElementById('btn-rules-apply').onclick = () => {
      const tol = Number(document.getElementById('opt-tolerance').value);
      if (!Number.isFinite(tol) || tol < 0 || tol > 1e9) {
        this.toast(this.t('errInvalidTol'), 'error');
        return;
      }
      this.policy = {
        tolerance_abs: tol,
        preserve_leading_zeros: document.getElementById('opt-leading-zeros').checked,
        trim_text: document.getElementById('opt-trim').checked,
        case_sensitive_text: document.getElementById('opt-case-sensitive').checked,
        case_sensitive_identifier: document.getElementById('opt-identifier-case').checked,
        distinct_null_zero: document.getElementById('opt-null-zero').checked,
        treat_ordinal_as_metadata: document.getElementById('opt-ordinal').checked
      };
      this.settings.policy = { ...this.policy };
      saveSettings(this.settings);
      this.syncPresetDropdown();
      this.updateRulesSummary();
      this.closeModals();
      if (this.fileA && this.fileB) this.runComparison();
    };

    // Mapping modal
    document.getElementById('btn-mapping-auto').onclick = () => this.renderMappingModal(true);
    document.getElementById('btn-mapping-apply').onclick = () => {
      const rows = document.querySelectorAll('#mapping-list [data-map-col-a]');
      const nextMap = {};
      let customCount = 0;
      rows.forEach((select) => {
        const colA = select.dataset.mapColA;
        const colB = select.value;
        if (colB) {
          nextMap[colA] = colB;
          if (colB !== colA) customCount++;
        } else {
          nextMap[colA] = null;
          customCount++;
        }
      });
      this.columnMappings = customCount > 0 ? nextMap : null;
      this.closeModals();
      if (this.fileA && this.fileB) this.runComparison();
    };

    document.querySelectorAll('input[name="export-format"]').forEach((radio) => {
      radio.onchange = () => this.syncExportModalUI();
    });
    document.getElementById('btn-export-confirm').onclick = () => this.executeExport();
  }

  openModal(id) {
    if (!document.querySelector('.modal-overlay.open')) this.modalOpener = document.activeElement;
    document.querySelectorAll('.modal-overlay.open').forEach((m) => m.classList.remove('open'));
    const modal = document.getElementById(id);
    if (!modal) return;
    modal.classList.add('open');
    document.body.classList.add('modal-open');
  }

  closeModals() {
    document.querySelectorAll('.modal-overlay.open').forEach((m) => m.classList.remove('open'));
    document.body.classList.remove('modal-open');
    this.modalOpener?.focus?.();
  }

  closeInspector() {
    document.getElementById('inspector-drawer').hidden = true;
    document.querySelectorAll('.diff-card.is-selected').forEach((c) => c.classList.remove('is-selected'));
  }

  confirm(message, action, okLabel) {
    document.getElementById('confirm-message').textContent = message;
    document.getElementById('btn-confirm-ok').textContent = okLabel || this.t('btnDelete');
    this.confirmAction = action;
    this.openModal('modal-confirm');
  }

  async copyText(text, btnId) {
    try {
      await navigator.clipboard.writeText(String(text ?? ''));
      const btn = document.getElementById(btnId);
      if (btn) {
        const old = btn.textContent;
        btn.textContent = this.t('detailCopied');
        setTimeout(() => { btn.textContent = old; }, 1200);
      }
    } catch { /* ignore */ }
  }

  // ---------- HOME ----------
  bindHomeEvents() {
    document.getElementById('btn-home-start').onclick = () => { location.hash = '#/compare'; };
    document.getElementById('btn-home-resume').onclick = () => { location.hash = '#/compare'; };
    document.querySelectorAll('.sample-chip').forEach((chip) => {
      chip.onclick = async () => {
        const key = chip.dataset.sample;
        location.hash = '#/compare';
        await this.loadSampleDataset(key);
      };
    });
  }

  buildDiffstatHtml(summary) {
    const exact = summary?.exact || 0;
    const equiv = summary?.equivalent || 0;
    const diff = summary?.different || 0;
    const unres = summary?.unresolved || 0;
    const total = exact + equiv + diff + unres;
    if (!total) return '';
    const pct = (n) => ((n / total) * 100).toFixed(1);
    return [
      exact ? `<i class="ds-exact" style="width:${pct(exact)}%"></i>` : '',
      equiv ? `<i class="ds-equiv" style="width:${pct(equiv)}%"></i>` : '',
      unres ? `<i class="ds-unres" style="width:${pct(unres)}%"></i>` : '',
      diff ? `<i class="ds-diff" style="width:${pct(diff)}%"></i>` : ''
    ].join('');
  }

  async renderHomeRecent() {
    const resumeBtn = document.getElementById('btn-home-resume');
    const draftSlot = document.getElementById('home-draft-slot');
    const listEl = document.getElementById('home-recent-list');
    const hasDraft = Boolean(this.fileA || this.fileB);
    resumeBtn.hidden = !hasDraft;

    if (hasDraft && !this.result) {
      draftSlot.innerHTML = `
        <div class="recent-card recent-card-draft" id="home-draft-card">
          <div class="recent-main">
            <div class="recent-titles"><span>${e(this.fileA?.name || '—')}</span><span class="recent-arrow">↔</span><span>${e(this.fileB?.name || '—')}</span></div>
            <div class="recent-meta"><span>${e(this.t('homeDraftTitle'))}</span></div>
          </div>
          <span class="btn btn-primary btn-xs">${e(this.t('homeDraftAction'))}</span>
        </div>
      `;
      draftSlot.querySelector('#home-draft-card').onclick = () => { location.hash = '#/compare'; };
    } else {
      draftSlot.innerHTML = '';
    }

    const items = await this.historyStore.list();
    const slice = items.slice(0, hasDraft && !this.result ? 3 : 4);
    if (!slice.length) {
      listEl.innerHTML = `<div class="empty-line">${e(this.t('homeEmptyRecent'))}</div>`;
      return;
    }
    listEl.innerHTML = slice.map((item) => this.renderRecentCardHtml(item, false)).join('');
    this.bindRecentCardActions(listEl, slice);
  }

  renderRecentCardHtml(item, showDelete = false) {
    const diffTotal = (item.summary?.different ?? 0) + (item.summary?.unresolved ?? 0);
    const totalCells = item.summary?.total_cells_checked ?? 0;
    const diffCls = diffTotal > 0 ? 'has-diff' : 'no-diff';
    const expiresLabel = item.expiresAt
      ? (item.expiresAt < Date.now()
        ? this.t('historyExpired')
        : this.t('historyExpires', formatRelativeDate(item.expiresAt, this.settings.lang)))
      : '';
    const fmt = String(item.formatA || 'xlsx').toLowerCase();
    const fmtCls = fmt === 'xlsx' ? 'fmt-xlsx' : fmt === 'csv' ? 'fmt-csv' : '';
    return `
      <div class="recent-card" data-session-id="${e(item.id)}" tabindex="0" role="button">
        <div class="recent-main">
          <span class="fmt-badge ${fmtCls}">${e(fmt.toUpperCase())}</span>
          <div class="recent-text">
            <div class="recent-titles">
              <span>${e(item.labelA)}</span>
              <span class="recent-arrow">→</span>
              <span>${e(item.labelB)}</span>
            </div>
            <div class="recent-meta">
              <span class="recent-diff ${diffCls} mono-num">${e(this.t('homeDiffCount', diffTotal))} (${e(this.t('homeCellsCount', totalCells))})</span>
              <span>·</span>
              <span>${e(formatRelativeDate(item.createdAt, this.settings.lang))}</span>
              ${item.redacted ? `<span>·</span><span>${e(this.t('historySummaryOnly'))}</span>` : ''}
              ${showDelete && expiresLabel ? `<span>·</span><span>${e(expiresLabel)}</span>` : ''}
            </div>
          </div>
        </div>
        <div class="recent-right">
          <div class="diffstat-bar" aria-hidden="true">${this.buildDiffstatHtml(item.summary)}</div>
          ${showDelete ? `
            <div class="recent-actions">
              <button type="button" class="btn btn-outline btn-xs" data-action="extend" data-id="${e(item.id)}">+7d</button>
              <button type="button" class="icon-btn icon-btn-xs" data-action="delete" data-id="${e(item.id)}" aria-label="${e(this.t('btnDelete'))}">
                <svg viewBox="0 0 24 24" width="13" height="13" fill="none" stroke="currentColor" stroke-width="2"><path d="M3 6h18M19 6v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V6m3 0V4a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2"/></svg>
              </button>
            </div>
          ` : `<svg class="recent-chevron" viewBox="0 0 24 24" width="16" height="16" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true"><path d="m9 18 6-6-6-6"/></svg>`}
        </div>
      </div>
    `;
  }

  bindRecentCardActions(container, items) {
    container.querySelectorAll('.recent-card').forEach((card) => {
      const id = card.dataset.sessionId;
      const open = () => this.restoreSession(id);
      card.onclick = (event) => { if (!event.target.closest('[data-action]')) open(); };
      card.onkeydown = (event) => {
        if (event.key === 'Enter' || event.key === ' ') { event.preventDefault(); open(); }
      };
    });
    container.querySelectorAll('[data-action="extend"]').forEach((btn) => {
      btn.onclick = async (event) => {
        event.stopPropagation();
        if (await this.historyStore.extend(btn.dataset.id)) {
          this.toast(this.t('historyExtended'));
          this.renderHistoryView();
        }
      };
    });
    container.querySelectorAll('[data-action="delete"]').forEach((btn) => {
      btn.onclick = (event) => {
        event.stopPropagation();
        const id = btn.dataset.id;
        const found = items.find((i) => i.id === id);
        this.confirm(this.t('historyConfirmDelete', found ? `${found.labelA} → ${found.labelB}` : ''), async () => {
          await this.historyStore.remove(id);
          this.renderHistoryView();
        });
      };
    });
  }

  // ---------- COMPARE EVENTS ----------
  bindCompareEvents() {
    for (const side of ['A', 'B']) {
      const lower = side.toLowerCase();
      const zone = document.getElementById(`dropzone-${lower}`);
      const input = document.getElementById(`file-input-${lower}`);
      zone.onclick = (event) => {
        if (event.target.closest('.source-actions') || event.target === input) return;
        input.click();
      };
      zone.onkeydown = (event) => {
        if (event.key === 'Enter' || event.key === ' ') { event.preventDefault(); input.click(); }
      };
      zone.ondragover = (event) => { event.preventDefault(); zone.classList.add('drag-over'); };
      zone.ondragleave = () => zone.classList.remove('drag-over');
      zone.ondrop = (event) => {
        event.preventDefault();
        zone.classList.remove('drag-over');
        if (event.dataTransfer.files[0]) this.loadFile(event.dataTransfer.files[0], side);
      };
      input.onchange = () => {
        if (input.files[0]) this.loadFile(input.files[0], side);
        input.value = '';
      };
    }

    const doSwap = () => {
      if (!this.fileA && !this.fileB) return;
      [this.fileA, this.fileB] = [this.fileB, this.fileA];
      [this.rawFiles.A, this.rawFiles.B] = [this.rawFiles.B, this.rawFiles.A];
      this.sheetOverrides = [];
      this.columnMappings = null;
      this.activeResultRedacted = false;
      this.updateSourcesUI();
      this.populateKeyColumnOptions();
      if (this.fileA && this.fileB) this.runComparison();
      else this.renderWorkspaceEmpty();
    };
    document.getElementById('btn-swap-files').onclick = doSwap;
    document.getElementById('btn-session-swap').onclick = doSwap;

    document.getElementById('btn-toggle-sources').onclick = () => {
      this.sourcesCollapsed = false;
      this.updateSessionBarUI();
    };
    document.getElementById('btn-collapse-sources').onclick = () => {
      this.sourcesCollapsed = true;
      this.updateSessionBarUI();
    };
    document.getElementById('btn-session-mapping').onclick = () => {
      if (this.fileA && this.fileB) { this.renderMappingModal(false); this.openModal('modal-mapping'); }
    };
    document.getElementById('btn-session-rules').onclick = () => {
      this.syncPolicyControlsFromState();
      this.openModal('modal-rules');
    };

    document.getElementById('opt-mode').onchange = (event) => {
      this.alignmentMode = event.target.value;
      this.updateConfigUI();
      if (this.alignmentMode === 'POSITIONAL') this.toast(this.t('errPositionalHint'), 'warning');
      if (this.fileA && this.fileB && (this.alignmentMode !== 'KEY' || this.keyColumn)) this.runComparison();
    };

    document.getElementById('opt-key-column').onchange = (event) => {
      this.keyColumn = event.target.value;
      if (this.fileA && this.fileB && this.alignmentMode === 'KEY' && this.keyColumn) this.runComparison();
    };

    document.getElementById('btn-direction-toggle').onclick = () => {
      this.direction = this.direction === 'A_TO_B' ? 'B_TO_A' : 'A_TO_B';
      this.updateConfigUI();
      if (this.fileA && this.fileB) this.runComparison();
    };

    document.getElementById('opt-preset').onchange = (event) => {
      const preset = findPreset(event.target.value);
      if (!preset) return;
      this.policy = { ...preset.policy };
      this.settings.policy = { ...this.policy };
      saveSettings(this.settings);
      this.syncPolicyControlsFromState();
      this.toast(this.t('presetApplied', preset.title[this.settings.lang]));
      if (this.fileA && this.fileB) this.runComparison();
    };

    document.getElementById('sample-dataset-select').onchange = async (event) => {
      const key = event.target.value;
      event.target.value = '';
      if (key) await this.loadSampleDataset(key);
    };

    document.getElementById('btn-open-mapping').onclick = () => {
      if (this.fileA && this.fileB) { this.renderMappingModal(false); this.openModal('modal-mapping'); }
    };
    document.getElementById('btn-open-rules').onclick = () => {
      this.syncPolicyControlsFromState();
      this.openModal('modal-rules');
    };
    document.getElementById('btn-run-compare').onclick = () => this.runComparison();
    document.getElementById('btn-cancel-work').onclick = () => {
      this.parseRev.A++; this.parseRev.B++; this.runRev++;
      this.worker.cancel();
      this.setBusy(0, true);
    };

    document.querySelectorAll('.filter-tab').forEach((tab) => {
      tab.onclick = () => {
        document.querySelectorAll('.filter-tab').forEach((t) => t.classList.remove('active'));
        tab.classList.add('active');
        this.activeFilter = tab.dataset.filter || 'ALL';
        this.gridPage = 0; this.listPage = 0;
        this.renderResults();
      };
    });

    document.getElementById('btn-view-grid').onclick = () => this.setViewMode('grid');
    document.getElementById('btn-view-unified').onclick = () => this.setViewMode('unified');
    document.getElementById('btn-view-list').onclick = () => this.setViewMode('list');

    document.getElementById('opt-changes-only').onchange = (ev) => {
      this.changesOnly = ev.target.checked;
      this.gridPage = 0; this.listPage = 0;
      this.renderResults();
    };

    document.getElementById('btn-density-toggle').onclick = () => {
      this.density = this.density === 'compact' ? 'comfortable' : 'compact';
      document.body.classList.toggle('density-compact', this.density === 'compact');
      document.getElementById('btn-density-toggle').textContent = this.density === 'compact' ? this.t('densityCompact') : this.t('densityComfortable');
    };

    document.getElementById('sheet-pair-view').onchange = (event) => {
      this.sheetPairView = event.target.value;
      this.gridPage = 0; this.listPage = 0;
      this.updateSummaryUI();
      this.renderResults();
    };

    document.getElementById('results-search').oninput = (event) => {
      this.searchQuery = event.target.value.trim().toLowerCase();
      this.gridPage = 0; this.listPage = 0;
      this.renderResults();
    };

    document.getElementById('btn-diff-prev').onclick = () => this.jumpToDiff(this.diffCursor - 1);
    document.getElementById('btn-diff-next').onclick = () => this.jumpToDiff(this.diffCursor + 1);
    document.getElementById('btn-zoom-out').onclick = () => this.setZoom(this.gridZoom - 0.1);
    document.getElementById('btn-zoom-in').onclick = () => this.setZoom(this.gridZoom + 0.1);
    document.getElementById('btn-warnings-toggle').onclick = () => {
      const drawer = document.getElementById('workbook-warnings');
      drawer.hidden = !drawer.hidden;
    };
    document.getElementById('btn-fullscreen').onclick = () => {
      document.body.classList.toggle('workspace-fullscreen');
    };
    document.getElementById('btn-open-export').onclick = () => {
      if (!this.result) return;
      document.getElementById('export-subtitle').textContent = this.t('exportSubtitle', this.result.summary.total_cells_checked);
      this.syncExportModalUI();
      this.openModal('modal-export');
    };

    document.getElementById('grid-prev').onclick = () => {
      if (this.viewMode === 'list') this.listPage = Math.max(0, this.listPage - 1);
      else this.gridPage = Math.max(0, this.gridPage - 1);
      this.renderResults();
    };
    document.getElementById('grid-next').onclick = () => {
      if (this.viewMode === 'list') this.listPage++;
      else this.gridPage++;
      this.renderResults();
    };
  }

  updateSessionBarUI() {
    const bar = document.getElementById('session-bar');
    const top = document.getElementById('workspace-top');
    const collapseBtn = document.getElementById('btn-collapse-sources');
    const showBar = Boolean(this.result && this.sourcesCollapsed);

    bar.hidden = !showBar;
    top.hidden = showBar;
    collapseBtn.hidden = !this.result;

    if (this.result) {
      const a = this.direction === 'A_TO_B' ? this.fileA?.name : this.fileB?.name;
      const b = this.direction === 'A_TO_B' ? this.fileB?.name : this.fileA?.name;
      document.getElementById('session-name-a').textContent = a || 'A';
      document.getElementById('session-name-b').textContent = b || 'B';
      const meta = this.alignmentMode === 'KEY' && this.keyColumn
        ? `${this.t('keyColLabel')}: ${this.keyColumn}`
        : this.modeLabel(this.alignmentMode);
      document.getElementById('session-meta-mode').textContent = meta;
    }
  }

  setViewMode(mode) {
    this.viewMode = mode;
    document.getElementById('btn-view-grid').classList.toggle('active', mode === 'grid');
    document.getElementById('btn-view-unified').classList.toggle('active', mode === 'unified');
    document.getElementById('btn-view-list').classList.toggle('active', mode === 'list');
    document.getElementById('grid-view-container').hidden = mode !== 'grid';
    document.getElementById('unified-view-container').hidden = mode !== 'unified';
    document.getElementById('list-view-container').hidden = mode !== 'list';
    document.getElementById('zoom-controls').hidden = mode === 'list';
    document.getElementById('btn-density-toggle').hidden = mode === 'list';
    document.getElementById('diff-minimap').hidden = mode === 'list';
    this.renderResults();
  }

  setZoom(next) {
    this.gridZoom = Math.max(0.8, Math.min(1.4, Math.round(next * 10) / 10));
    document.getElementById('zoom-label').textContent = `${Math.round(this.gridZoom * 100)}%`;
    const fontPx = Math.round(12 * this.gridZoom * 10) / 10;
    document.getElementById('results-body-wrap').style.setProperty('--grid-font-size', `${fontPx}px`);
  }

  populatePresetSelect() {
    const select = document.getElementById('opt-preset');
    if (!select) return;
    select.innerHTML = `<option value="">${e(this.t('presetCustom'))}</option>` +
      RULE_PRESETS.map((p) => `<option value="${e(p.id)}">${e(p.title[this.settings.lang])}</option>`).join('');
    this.syncPresetDropdown();
  }

  syncPresetDropdown() {
    const select = document.getElementById('opt-preset');
    if (select) select.value = matchPresetId(this.policy);
  }

  syncPolicyControlsFromState() {
    document.getElementById('opt-tolerance').value = this.policy.tolerance_abs ?? 0;
    document.getElementById('opt-leading-zeros').checked = this.policy.preserve_leading_zeros !== false;
    document.getElementById('opt-trim').checked = this.policy.trim_text !== false;
    document.getElementById('opt-case-sensitive').checked = Boolean(this.policy.case_sensitive_text);
    document.getElementById('opt-identifier-case').checked = this.policy.case_sensitive_identifier !== false;
    document.getElementById('opt-null-zero').checked = this.policy.distinct_null_zero !== false;
    document.getElementById('opt-ordinal').checked = this.policy.treat_ordinal_as_metadata !== false;
    this.syncPresetDropdown();
    this.updateRulesSummary();
  }

  updateConfigUI() {
    document.getElementById('opt-mode').value = this.alignmentMode;
    document.getElementById('key-col-wrap').hidden = this.alignmentMode !== 'KEY';
    document.getElementById('btn-direction-toggle').textContent = this.direction === 'A_TO_B' ? 'A → B' : 'B → A';
    document.getElementById('btn-open-mapping').disabled = !this.fileA || !this.fileB;
    document.getElementById('btn-run-compare').disabled = !this.fileA || !this.fileB || this.busyCount > 0;
  }

  // ---------- File Loading ----------
  async loadSampleDataset(key) {
    const sample = SAMPLE_DATASETS[key];
    if (!sample) return;
    this.parseRev.A++; this.parseRev.B++;
    this.sheetOverrides = [];
    this.columnMappings = null;
    this.activeResultRedacted = false;
    this.fileA = structuredClone(sample.fileA);
    this.fileB = structuredClone(sample.fileB);
    this.rawFiles = { A: null, B: null };
    this.sheetPairView = 'ALL';
    if (sample.keyColumn) {
      this.alignmentMode = 'KEY';
      this.keyColumn = sample.keyColumn;
    } else {
      this.alignmentMode = 'ORDERED_SEQUENCE';
      this.keyColumn = '';
    }
    this.populateKeyColumnOptions();
    this.updateSourcesUI();
    this.updateConfigUI();
    await this.runComparison();
  }

  async loadFile(file, side) {
    const rev = ++this.parseRev[side];
    this.runRev++;
    this.setBusy(1, false, this.t('processingParse'));
    try {
      this.result = null;
      this.sourcesCollapsed = false;
      this.activeResultRedacted = false;
      this.sheetOverrides = [];
      this.columnMappings = null;
      this.sheetPairView = 'ALL';
      const parsed = await this.worker.call({ type: 'parse', file });
      if (rev !== this.parseRev[side]) return;
      this[`file${side}`] = parsed;
      this.rawFiles[side] = file;
      this.updateSourcesUI();
      this.populateKeyColumnOptions();
      this.updateConfigUI();
      this.updateSessionBarUI();

      if (this.fileA && this.fileB) {
        if (this.reviewSheetMapping()) await this.runComparison();
        else this.renderWorkspaceEmpty();
      } else {
        this.renderWorkspaceEmpty();
      }
    } catch (error) {
      if (rev === this.parseRev[side] && error.message !== 'Đã hủy xử lý.') this.toast(error.message, 'error');
    } finally {
      this.setBusy(-1);
    }
  }

  isDuplicateLoadedFiles() {
    const a = this.rawFiles.A;
    const b = this.rawFiles.B;
    return Boolean(a && b && a.name === b.name && a.size === b.size && a.lastModified === b.lastModified);
  }

  updateSourcesUI() {
    const dup = this.isDuplicateLoadedFiles();
    const dupBanner = document.getElementById('duplicate-warning');
    dupBanner.hidden = !dup;
    if (dup) dupBanner.textContent = this.t('duplicateWarning');

    for (const side of ['A', 'B']) {
      const lower = side.toLowerCase();
      const file = this[`file${side}`];
      const card = document.getElementById(`dropzone-${lower}`);
      const nameEl = document.getElementById(`source-name-${lower}`);
      const metaEl = document.getElementById(`source-meta-${lower}`);
      const actionsEl = document.getElementById(`source-actions-${lower}`);
      card.classList.toggle('is-duplicate', dup);

      if (file) {
        nameEl.textContent = file.name;
        const rows = (file.tables || [file]).reduce((n, t) => n + t.rows.length, 0);
        const cols = (file.headers || []).length;
        const parts = [String(file.format || 'file').toUpperCase()];
        if (file.tables && file.tables.length > 1) parts.push(`${file.tables.length} ${this.t('sheetsUnit')}`);
        parts.push(`${rows} ${this.t('rowsUnit')}`);
        if (cols) parts.push(`${cols} ${this.t('colsUnit')}`);
        metaEl.textContent = parts.join(' · ');

        actionsEl.innerHTML = `
          <button type="button" class="btn btn-outline btn-xs" data-src-action="preview">${e(this.t('previewFile'))}</button>
          <button type="button" class="icon-btn icon-btn-xs" data-src-action="clear" aria-label="${e(this.t('clearFile'))}" title="${e(this.t('clearFile'))}">
            <svg viewBox="0 0 24 24" width="13" height="13" fill="none" stroke="currentColor" stroke-width="2"><path d="M18 6 6 18M6 6l12 12"/></svg>
          </button>
        `;
        actionsEl.querySelector('[data-src-action="preview"]').onclick = (ev) => { ev.stopPropagation(); this.openPreviewModal(side); };
        actionsEl.querySelector('[data-src-action="clear"]').onclick = (ev) => {
          ev.stopPropagation();
          this.parseRev[side]++;
          this[`file${side}`] = null;
          this.rawFiles[side] = null;
          this.result = null;
          this.sourcesCollapsed = false;
          this.closeInspector();
          this.updateSourcesUI();
          this.populateKeyColumnOptions();
          this.updateConfigUI();
          this.updateSessionBarUI();
          this.renderWorkspaceEmpty();
        };
      } else {
        nameEl.textContent = this.t('dropHint');
        metaEl.textContent = this.t('dropFormats');
        actionsEl.innerHTML = '';
      }
    }
  }

  openPreviewModal(side, sheetName = null) {
    const file = this[`file${side}`];
    if (!file) return;
    const tables = file.tables || [file];
    const active = sheetName ? tables.find((t) => (t.sheetName || t.name) === sheetName) || tables[0] : tables[0];
    document.getElementById('preview-modal-title').textContent = file.name;
    document.getElementById('preview-subtitle').textContent = this.t('previewShowing', Math.min(8, active.rows.length), active.rows.length);

    const tabsEl = document.getElementById('preview-sheet-tabs');
    if (tables.length > 1) {
      tabsEl.hidden = false;
      tabsEl.innerHTML = tables.map((tbl) => {
        const sName = tbl.sheetName || tbl.name;
        return `<button type="button" class="sheet-tab ${tbl === active ? 'active' : ''}" data-sheet="${e(sName)}">${e(sName)}</button>`;
      }).join('');
      tabsEl.querySelectorAll('.sheet-tab').forEach((btn) => { btn.onclick = () => this.openPreviewModal(side, btn.dataset.sheet); });
    } else {
      tabsEl.hidden = true;
    }

    const wrap = document.getElementById('preview-table-wrap');
    wrap.innerHTML = !active.headers.length
      ? `<div class="empty-line" style="border:0">${e(this.t('previewEmpty'))}</div>`
      : `<table class="diff-table"><thead><tr><th class="col-idx">#</th>${active.headers.map((h) => `<th>${e(h)}</th>`).join('')}</tr></thead><tbody>${active.rows.slice(0, 8).map((row, i) => `<tr><td class="col-idx mono-num">${i + 1}</td>${active.headers.map((_, ci) => `<td>${(row[ci] ?? '') === '' ? '<span class="empty-cell">—</span>' : e(row[ci])}</td>`).join('')}</tr>`).join('')}</tbody></table>`;
    this.openModal('modal-preview');
  }

  populateKeyColumnOptions() {
    const select = document.getElementById('opt-key-column');
    if (!this.fileA || !this.fileB) {
      select.innerHTML = `<option value="">${e(this.t('keyColPlaceholder'))}</option>`;
      this.keyColumn = '';
      return;
    }
    const common = (this.fileA.headers || []).filter((h) => (this.fileB.headers || []).includes(h));
    const guess = common.find((h) => /mã|^id$|code|sku/i.test(h) && !/^(#|no\.?|stt|số thứ tự)$/i.test(h));
    select.innerHTML = `<option value="">${e(this.t('keyColPlaceholder'))}</option>` +
      common.map((h) => `<option value="${e(h)}">${e(h)}</option>`).join('');
    if (this.keyColumn && common.includes(this.keyColumn)) select.value = this.keyColumn;
    else { this.keyColumn = guess || common[0] || ''; select.value = this.keyColumn; }
  }

  workbookMapping() {
    if (!this.fileA || !this.fileB || (!this.fileA.tables && !this.fileB.tables)) return null;
    return mapSheets((this.fileA.tables || [this.fileA]).map(describeSheet), (this.fileB.tables || [this.fileB]).map(describeSheet), this.sheetOverrides);
  }

  reviewSheetMapping() {
    const panel = document.getElementById('sheet-mapping-review');
    const plan = this.workbookMapping();
    panel.hidden = !plan || plan.complete;
    if (!plan || plan.complete) return true;
    const a = this.fileA.tables || [this.fileA];
    const b = this.fileB.tables || [this.fileB];
    panel.innerHTML = `<strong>${e(this.t('sheetMatchTitle'))}</strong> — ${e(this.t('sheetMatchDesc', plan.pairs.length))}<div class="sm-row">${plan.unresolvedA.map((i) => `<label class="field-inline"><span>${e(a[i].sheetName || a[i].name)}</span><select class="control-select" data-map-sheet="${i}"><option value="">—</option>${plan.unresolvedB.map((j) => `<option value="${j}">${e(b[j].sheetName || b[j].name)}</option>`).join('')}<option value="NONE">${e(this.t('sheetOnlyA'))}</option></select></label>`).join('')}<button type="button" class="btn btn-primary btn-xs" id="apply-sheet-map">${e(this.t('sheetApply'))}</button><button type="button" class="btn btn-outline btn-xs" id="keep-sheet-sep">${e(this.t('sheetKeepSeparate'))}</button></div>`;
    panel.querySelector('#apply-sheet-map').onclick = () => {
      const additions = [...panel.querySelectorAll('[data-map-sheet]')].filter((el) => el.value !== '').map((el) => ({ a: a[Number(el.dataset.mapSheet)].sheetName || a[Number(el.dataset.mapSheet)].name, b: el.value === 'NONE' ? null : b[Number(el.value)].sheetName || b[Number(el.value)].name }));
      try {
        mapSheets(a.map(describeSheet), b.map(describeSheet), [...this.sheetOverrides, ...additions]);
        this.sheetOverrides.push(...additions);
        if (this.reviewSheetMapping()) this.runComparison();
      } catch (error) { this.toast(error.message, 'error'); }
    };
    panel.querySelector('#keep-sheet-sep').onclick = () => {
      this.sheetOverrides.push(...plan.unresolvedA.map((i) => ({ a: a[i].sheetName || a[i].name, b: null })), ...plan.unresolvedB.map((j) => ({ a: null, b: b[j].sheetName || b[j].name })));
      this.reviewSheetMapping();
      this.runComparison();
    };
    return false;
  }

  renderMappingModal(autoMatch = false) {
    const aHeaders = this.fileA?.headers || [];
    const bHeaders = this.fileB?.headers || [];
    const listEl = document.getElementById('mapping-list');
    const resolve = (colA) => {
      if (autoMatch) return bHeaders.find((hb) => hb.trim().toLowerCase() === colA.trim().toLowerCase()) || '';
      if (this.columnMappings && Object.prototype.hasOwnProperty.call(this.columnMappings, colA)) return this.columnMappings[colA] || '';
      return bHeaders.includes(colA) ? colA : '';
    };
    listEl.innerHTML = aHeaders.map((colA) => {
      const sel = resolve(colA);
      return `<div class="mapping-row"><div class="mapping-col-a" title="${e(colA)}">${e(colA)}</div><div class="mapping-arrow">→</div><select class="control-select" data-map-col-a="${e(colA)}"><option value="">${e(this.t('mappingUnpaired'))}</option>${bHeaders.map((cb) => `<option value="${e(cb)}" ${cb === sel ? 'selected' : ''}>${e(cb)}</option>`).join('')}</select></div>`;
    }).join('');
    const refresh = () => {
      const paired = new Set(); let pairs = 0;
      listEl.querySelectorAll('[data-map-col-a]').forEach((s) => { if (s.value) { pairs++; paired.add(s.value); } });
      document.getElementById('mapping-summary').textContent = this.t('mappingSummary', pairs, aHeaders.length - pairs, bHeaders.length - paired.size);
    };
    listEl.querySelectorAll('[data-map-col-a]').forEach((s) => { s.onchange = refresh; });
    refresh();
  }

  applyManualMapping(fileA, fileB) {
    if (!this.columnMappings || fileB.tables) return fileB;
    const rev = {};
    for (const [colA, colB] of Object.entries(this.columnMappings)) {
      if (colB && colB !== colA) rev[colB] = colA;
    }
    return Object.keys(rev).length ? { ...fileB, headers: fileB.headers.map((h) => rev[h] || h) } : fileB;
  }

  // ---------- Run Comparison ----------
  setBusy(delta, reset = false, text = '') {
    this.busyCount = reset ? 0 : Math.max(0, this.busyCount + delta);
    document.getElementById('compare-processing').hidden = this.busyCount === 0;
    document.getElementById('compare-status-text').textContent = this.busyCount > 0 ? text : '';
    document.getElementById('btn-run-label').textContent = this.busyCount > 0 ? this.t('btnRunning') : this.t('btnRun');
    this.updateConfigUI();
  }

  async runComparison() {
    if (!this.fileA || !this.fileB) { this.toast(this.t('errNeedBoth'), 'warning'); return; }
    if (!this.reviewSheetMapping()) return;
    if (this.alignmentMode === 'KEY' && !this.keyColumn) { this.toast(this.t('errKeyMissing'), 'warning'); return; }

    const rev = ++this.runRev;
    document.getElementById('comparison-error').hidden = true;
    this.closeInspector();

    const srcA = this.direction === 'A_TO_B' ? this.fileA : this.fileB;
    const srcB = this.direction === 'A_TO_B' ? this.fileB : this.fileA;
    const effectiveB = this.applyManualMapping(srcA, srcB);

    this.setBusy(1, false, this.t('processingCompare'));
    const start = performance.now();
    try {
      const result = await this.worker.call({
        type: 'compare',
        fileA: srcA,
        fileB: effectiveB,
        sheetOverrides: this.sheetOverrides,
        policy: { ...this.policy, policy_id: matchPresetId(this.policy) || 'web-custom-policy' },
        keyColumn: this.alignmentMode === 'KEY' ? this.keyColumn : null,
        alignmentMode: this.alignmentMode,
        treatOrdinalAsMetadata: this.policy.treat_ordinal_as_metadata !== false
      });
      if (rev !== this.runRev) return;

      const durationMs = Math.round((performance.now() - start) * 100) / 100;
      const sessionId = crypto.randomUUID();
      result.metadata = { clientId: sessionId, durationMs, formatA: srcA.format, formatB: srcB.format, policy: { ...this.policy }, direction: this.direction };
      this.result = result;
      this.activeSessionId = sessionId;
      this.activeResultRedacted = false;
      this.sourcesCollapsed = true; // Auto-collapse top dropzones so grid gets max height!
      this.gridPage = 0; this.listPage = 0; this.activeFilter = 'ALL'; this.searchQuery = '';
      document.getElementById('results-search').value = '';
      document.querySelectorAll('.filter-tab').forEach((t) => t.classList.toggle('active', t.dataset.filter === 'ALL'));

      this.updateSessionBarUI();
      this.updateWorkbookControls();
      this.updateSummaryUI();
      this.showResultsSurface(true);
      this.renderResults();

      if (this.settings.autoSaveHistory) {
        await this.historyStore.save({
          id: sessionId,
          labelA: srcA.name, labelB: srcB.name, formatA: srcA.format, formatB: srcB.format,
          summary: result.summary, durationMs, alignmentMode: this.alignmentMode, keyColumn: this.keyColumn, policy: this.policy,
          snapshot: { fileA: srcA, fileB: srcB, result, alignmentMode: this.alignmentMode, keyColumn: this.keyColumn, direction: this.direction, policy: { ...this.policy } }
        });
      }
    } catch (error) {
      if (rev === this.runRev && error.message !== 'Đã hủy xử lý.') {
        this.result = null;
        this.sourcesCollapsed = false;
        this.updateSessionBarUI();
        this.showResultsSurface(false);
        const errEl = document.getElementById('comparison-error');
        errEl.textContent = error.message;
        errEl.hidden = false;
        this.toast(error.message, 'error');
      }
    } finally {
      this.setBusy(-1);
    }
  }

  async restoreSession(id) {
    const rec = await this.historyStore.get(id);
    if (!rec) return;
    if (rec.snapshot?.result) {
      this.fileA = rec.snapshot.fileA;
      this.fileB = rec.snapshot.fileB;
      this.rawFiles = { A: null, B: null };
      this.result = rec.snapshot.result;
      this.alignmentMode = rec.snapshot.alignmentMode || 'ORDERED_SEQUENCE';
      this.keyColumn = rec.snapshot.keyColumn || '';
      this.direction = rec.snapshot.direction || 'A_TO_B';
      this.policy = { ...DEFAULT_POLICY, ...(rec.snapshot.policy || {}) };
      this.activeResultRedacted = false;
      this.sourcesCollapsed = true;
      this.activeSessionId = rec.id;
      this.sheetPairView = 'ALL'; this.activeFilter = 'ALL'; this.gridPage = 0; this.listPage = 0;
      this.populateKeyColumnOptions();
      this.syncPolicyControlsFromState();
      this.updateSourcesUI();
      this.updateConfigUI();
      this.updateSessionBarUI();
      this.updateWorkbookControls();
      this.updateSummaryUI();
      this.showResultsSurface(true);
      this.renderResults();
      location.hash = '#/compare';
    } else {
      this.toast(this.t('historyRedactedNotice'), 'warning');
    }
  }

  showResultsSurface(show) {
    document.getElementById('results-layout-shell').hidden = !show;
    document.getElementById('workspace-empty').hidden = show;
  }

  renderWorkspaceEmpty() {
    this.showResultsSurface(false);
    this.closeInspector();
    const wrap = document.getElementById('single-preview-wrap');
    const hint = document.getElementById('empty-hint-box');
    const only = this.fileA && !this.fileB ? this.fileA : (!this.fileA && this.fileB ? this.fileB : null);
    if (only?.headers?.length) {
      hint.hidden = true; wrap.hidden = false;
      wrap.innerHTML = `<table class="diff-table"><thead><tr><th class="col-idx">#</th>${only.headers.map((h) => `<th>${e(h)}</th>`).join('')}</tr></thead><tbody>${only.rows.slice(0, 12).map((row, idx) => `<tr><td class="col-idx mono-num">${idx + 1}</td>${only.headers.map((_, ci) => `<td>${(row[ci] ?? '') === '' ? '<span class="empty-cell">—</span>' : e(row[ci])}</td>`).join('')}</tr>`).join('')}</tbody></table>`;
    } else {
      wrap.hidden = true; hint.hidden = false;
    }
  }

  displayedResult() {
    if (!this.result) return null;
    if (this.result.sheetResults && this.sheetPairView !== 'ALL') {
      return this.result.sheetResults.find((r) => r.pair.id === this.sheetPairView) || this.result;
    }
    return this.result;
  }

  updateWorkbookControls() {
    const sel = document.getElementById('sheet-pair-view');
    const warnBtn = document.getElementById('btn-warnings-toggle');
    const warnDrawer = document.getElementById('workbook-warnings');
    const redacted = document.getElementById('redacted-notice');
    redacted.hidden = !this.activeResultRedacted;
    if (this.activeResultRedacted) redacted.textContent = this.t('historyRedactedNotice');

    if (this.result?.sheetResults?.length > 1) {
      sel.hidden = false;
      sel.innerHTML = `<option value="ALL">${e(this.t('sheetScopeAll', this.result.sheetResults.length))}</option>` +
        this.result.sheetResults.map((r) => `<option value="${e(r.pair.id)}">${e(r.label)}</option>`).join('');
      if (!this.result.sheetResults.some((r) => r.pair.id === this.sheetPairView)) this.sheetPairView = 'ALL';
      sel.value = this.sheetPairView;
    } else {
      sel.hidden = true;
    }

    const warnings = this.result?.report?.warnings || [];
    if (warnings.length) {
      warnBtn.hidden = false;
      warnBtn.textContent = this.t('warningsBtn', warnings.length);
      warnDrawer.textContent = warnings.join(' · ');
      warnDrawer.hidden = true;
    } else {
      warnBtn.hidden = true;
      warnDrawer.hidden = true;
    }
  }

  updateSummaryUI() {
    const scope = this.displayedResult();
    if (!scope) return;
    const s = scope.summary;
    const total = s.total_cells_checked || 0;
    const matched = (s.exact || 0) + (s.equivalent || 0);
    const rate = total > 0 ? `${((matched / total) * 100).toFixed(total === matched ? 0 : 1)}%` : '—';

    document.getElementById('cnt-rate').textContent = rate;
    document.getElementById('cnt-total').textContent = total.toLocaleString();
    document.getElementById('cnt-diff').textContent = (s.different || 0).toLocaleString();
    document.getElementById('cnt-unres').textContent = (s.unresolved || 0).toLocaleString();
    document.getElementById('cnt-equiv').textContent = (s.equivalent || 0).toLocaleString();
    document.getElementById('cnt-exact').textContent = (s.exact || 0).toLocaleString();
    document.getElementById('cnt-rows').textContent = `+${s.added_rows || 0}/−${s.removed_rows || 0}`;
    document.getElementById('summary-diffstat').innerHTML = this.buildDiffstatHtml(s);
  }

  getFilteredRows() {
    const scope = this.displayedResult();
    if (!scope) return { headers: [], rows: [] };
    const { headers, alignedRows } = scope;
    const q = this.searchQuery;
    const rows = alignedRows.filter((row) => {
      if (this.changesOnly && (row.rowStatus === 'EXACT' || row.rowStatus === 'EQUIVALENT')) return false;
      if (this.activeFilter === 'ROWS') {
        if (row.rowStatus !== 'ADDED' && row.rowStatus !== 'REMOVED') return false;
      } else if (this.activeFilter !== 'ALL' && row.rowStatus !== this.activeFilter) {
        return false;
      }
      if (!q) return true;
      if (String(row.key ?? '').toLowerCase().includes(q)) return true;
      if ((row.rowA || []).some((v) => String(v ?? '').toLowerCase().includes(q))) return true;
      if ((row.rowB || []).some((v) => String(v ?? '').toLowerCase().includes(q))) return true;
      return headers.some((h) => h.toLowerCase().includes(q) && (row.cellComparisons?.[h]?.status === 'DIFFERENT' || row.cellComparisons?.[h]?.status === 'UNRESOLVED'));
    });
    return { headers, rows };
  }

  gutterSymbol(rowStatus) {
    if (rowStatus === 'ADDED') return `<span class="g-sym g-add" title="${e(this.t('gutterAdd'))}">+</span>`;
    if (rowStatus === 'REMOVED') return `<span class="g-sym g-rem" title="${e(this.t('gutterRem'))}">−</span>`;
    if (rowStatus === 'DIFFERENT') return `<span class="g-sym g-mod" title="${e(this.t('gutterMod'))}">~</span>`;
    if (rowStatus === 'UNRESOLVED') return `<span class="g-sym g-unr" title="${e(this.t('gutterUnres'))}">?</span>`;
    return '';
  }

  statusLabel(status) {
    return ({
      EXACT: this.t('exactRow'),
      EQUIVALENT: this.t('equivalentRow'),
      DIFFERENT: this.t('modifiedRow'),
      UNRESOLVED: this.t('unresolvedRow'),
      ADDED: this.t('addedRow'),
      REMOVED: this.t('removedRow')
    })[status] || status;
  }

  renderResults() {
    if (!this.result) return;
    const { headers, rows } = this.getFilteredRows();
    const scope = this.displayedResult();
    this.computeDiffLocations(rows, headers);

    if (this.viewMode === 'grid') this.renderGrid(rows, headers, scope);
    else if (this.viewMode === 'unified') this.renderUnified(rows, headers);
    else this.renderList(rows, headers);

    if (this.viewMode !== 'list') {
      const totalPages = Math.max(1, Math.ceil(rows.length / GRID_PAGE_SIZE));
      const page = Math.min(this.gridPage, totalPages - 1);
      this.renderMinimap(rows.slice(page * GRID_PAGE_SIZE, (page + 1) * GRID_PAGE_SIZE));
    }
  }

  renderMinimap(slice) {
    const rail = document.getElementById('diff-minimap');
    if (!rail || !slice.length) { if (rail) rail.innerHTML = ''; return; }
    const ticks = [];
    slice.forEach((row, idx) => {
      let cls = '';
      if (row.rowStatus === 'ADDED') cls = 't-add';
      else if (row.rowStatus === 'REMOVED') cls = 't-rem';
      else if (row.rowStatus === 'DIFFERENT') cls = 't-diff';
      else if (row.rowStatus === 'UNRESOLVED') cls = 't-unres';
      if (!cls) return;
      const top = (idx / slice.length) * 100;
      const h = Math.max(100 / slice.length, 1.4);
      ticks.push(`<button type="button" class="mm-tick ${cls}" style="top:${top.toFixed(2)}%;height:${h.toFixed(2)}%" data-mm-row="${idx}" aria-label="Row ${idx + 1}"></button>`);
    });
    rail.innerHTML = ticks.join('');
    rail.querySelectorAll('.mm-tick').forEach((btn) => {
      btn.onclick = () => {
        const rIdx = Number(btn.dataset.mmRow);
        const target = document.querySelector(`#results-body-wrap tr[data-ridx="${rIdx}"]`);
        target?.scrollIntoView({ block: 'center', behavior: 'smooth' });
      };
    });
  }

  computeDiffLocations(filteredRows, headers) {
    const locs = [];
    const maxPage = Math.max(0, Math.ceil(filteredRows.length / GRID_PAGE_SIZE) - 1);
    const page = Math.min(this.gridPage, maxPage);
    const visible = filteredRows.slice(page * GRID_PAGE_SIZE, (page + 1) * GRID_PAGE_SIZE);
    visible.forEach((row, rIdx) => {
      headers.forEach((field, fIdx) => {
        const cmp = row.cellComparisons?.[field];
        if (cmp && (cmp.status === 'DIFFERENT' || cmp.status === 'UNRESOLVED')) locs.push({ rowIdx: rIdx, colIdx: fIdx, row, field, cmp });
      });
    });
    this.diffLocations = locs;
    const stepper = document.getElementById('diff-stepper');
    if (locs.length && this.viewMode !== 'list') {
      stepper.hidden = false;
      if (this.diffCursor < 0 || this.diffCursor >= locs.length) this.diffCursor = 0;
      document.getElementById('diff-stepper-label').textContent = `${this.diffCursor + 1} / ${locs.length}`;
      this.focusedCoord = `${locs[this.diffCursor].rowIdx}:${locs[this.diffCursor].colIdx}`;
    } else {
      stepper.hidden = true;
      this.diffCursor = -1;
      this.focusedCoord = null;
    }
  }

  jumpToDiff(nextIdx) {
    if (!this.diffLocations.length) return;
    const len = this.diffLocations.length;
    this.diffCursor = ((nextIdx % len) + len) % len;
    const loc = this.diffLocations[this.diffCursor];
    this.focusedCoord = `${loc.rowIdx}:${loc.colIdx}`;
    document.getElementById('diff-stepper-label').textContent = `${this.diffCursor + 1} / ${len}`;

    document.querySelectorAll('.diff-table td.cell-focused').forEach((td) => td.classList.remove('cell-focused'));
    const targets = document.querySelectorAll(`.diff-table td[data-row="${loc.rowIdx}"][data-col="${loc.colIdx}"]`);
    targets.forEach((td) => td.classList.add('cell-focused'));
    targets[0]?.scrollIntoView({ block: 'center', inline: 'center', behavior: 'smooth' });

    if (!document.getElementById('inspector-drawer').hidden) {
      const { headers, rows } = this.getFilteredRows();
      this.openInspector(loc.field, loc.row, loc.cmp, rows, headers);
    }
  }

  renderGrid(filteredRows, headers, scope) {
    const totalPages = Math.max(1, Math.ceil(filteredRows.length / GRID_PAGE_SIZE));
    this.gridPage = Math.min(this.gridPage, totalPages - 1);
    const slice = filteredRows.slice(this.gridPage * GRID_PAGE_SIZE, (this.gridPage + 1) * GRID_PAGE_SIZE);

    document.getElementById('label-table-a').textContent = scope?.pair ? (scope.pair.nameA || '—') : ((this.direction === 'A_TO_B' ? this.fileA?.name : this.fileB?.name) || '');
    document.getElementById('label-table-b').textContent = scope?.pair ? (scope.pair.nameB || '—') : ((this.direction === 'A_TO_B' ? this.fileB?.name : this.fileA?.name) || '');

    for (const side of ['A', 'B']) {
      const container = document.getElementById(`table-container-${side.toLowerCase()}`);
      if (!slice.length) {
        container.innerHTML = `<div class="empty-hint-box" style="padding:36px">${e(this.t('noRowsMatch'))}</div>`;
        continue;
      }

      const bodyHtml = slice.map((row, rIdx) => {
        const lineNum = this.gridPage * GRID_PAGE_SIZE + rIdx + 1;
        const rowCls = row.rowStatus === 'ADDED' ? 'row-added' : row.rowStatus === 'REMOVED' ? 'row-removed' : '';
        const srcHeaders = row[`headers${side}`] || (side === 'A' ? this.fileA?.headers : this.fileB?.headers) || [];
        const srcLine = side === 'A' ? row.sourceLineA : row.sourceLineB;
        const idxLabel = srcLine ?? (row[`row${side}`] ? lineNum : '—');
        const sym = this.gutterSymbol(row.rowStatus);

        const tds = headers.map((h, cIdx) => {
          const valIdx = srcHeaders.indexOf(h);
          const rawVal = valIdx >= 0 ? (row[`row${side}`]?.[valIdx] ?? '') : '';
          const cmp = row.cellComparisons?.[h];
          const status = cmp?.status;
          const stCls = status === 'EXACT' ? 'cell-exact' : status === 'EQUIVALENT' ? 'cell-equiv' : status === 'DIFFERENT' ? 'cell-diff' : status === 'UNRESOLVED' ? 'cell-unres' : '';
          const focusCls = this.focusedCoord === `${rIdx}:${cIdx}` ? ' cell-focused' : '';
          const imgUrl = side === 'A' ? cmp?.imageDataUrlA : cmp?.imageDataUrlB;
          let content = rawVal === '' ? '<span class="empty-cell">—</span>' : e(rawVal);
          if (imgUrl) {
            const pText = (side === 'A' ? cmp?.imagePlacementA : cmp?.imagePlacementB) === 'drawingAnchor' ? this.t('imageOverCells') : this.t('imageInCell');
            content = `<span class="grid-img-cell"><img src="${e(imgUrl)}" alt="${e(pText)}"><span>${e(pText)}</span></span>`;
          } else if (status === 'DIFFERENT' && cmp) {
            const diffHtml = side === 'A' ? cmp.diffHtmlA : cmp.diffHtmlB;
            if (diffHtml) content = diffHtml;
          }
          const titleAttr = rawVal !== '' ? ` title="${e(rawVal)}"` : '';
          return `<td class="${stCls}${focusCls}${rawVal === '' ? ' empty-cell-box' : ''}" tabindex="0" data-row="${rIdx}" data-col="${cIdx}"${titleAttr}>${content}</td>`;
        }).join('');

        return `<tr class="${rowCls}" data-ridx="${rIdx}"><td class="col-idx mono-num" data-rationale="${rIdx}">${sym}${e(idxLabel)}</td>${tds}</tr>`;
      }).join('');

      container.innerHTML = `<table class="diff-table"><thead><tr><th class="col-idx">#</th>${headers.map((h) => `<th>${e(h)}</th>`).join('')}</tr></thead><tbody>${bodyHtml}</tbody></table>`;

      container.querySelectorAll('td[data-rationale]').forEach((td) => { td.onclick = () => this.openRationaleModal(slice[Number(td.dataset.rationale)]); });
      container.querySelectorAll('td[data-row]').forEach((td) => {
        const inspect = () => {
          const rIdx = Number(td.dataset.row);
          const cIdx = Number(td.dataset.col);
          const cmp = this.resolveComparisonForCell(slice[rIdx], headers[cIdx]);
          if (cmp) this.openInspector(headers[cIdx], slice[rIdx], cmp, filteredRows, headers);
        };
        td.onclick = inspect;
        td.onkeydown = (ev) => { if (ev.key === 'Enter') inspect(); };
      });
    }

    // Synchronized scroll + dynamic sticky-column shadow
    const a = document.getElementById('table-container-a');
    const b = document.getElementById('table-container-b');
    let locking = false;
    const syncScroll = (from, to) => {
      from.classList.toggle('scrolled-x', from.scrollLeft > 1);
      if (locking) return;
      locking = true;
      to.scrollTop = from.scrollTop;
      to.scrollLeft = from.scrollLeft;
      to.classList.toggle('scrolled-x', to.scrollLeft > 1);
      requestAnimationFrame(() => { locking = false; });
    };
    a.onscroll = () => syncScroll(a, b);
    b.onscroll = () => syncScroll(b, a);

    // Synchronized row hover across both panes
    const grid = document.getElementById('grid-view-container');
    grid.onmouseover = (ev) => {
      const tr = ev.target.closest('tr[data-ridx]');
      if (!tr) return;
      const ridx = tr.dataset.ridx;
      grid.querySelectorAll(`tr[data-ridx="${ridx}"]`).forEach((el) => el.classList.add('row-hover'));
    };
    grid.onmouseout = (ev) => {
      const tr = ev.target.closest('tr[data-ridx]');
      if (!tr) return;
      const ridx = tr.dataset.ridx;
      grid.querySelectorAll(`tr[data-ridx="${ridx}"]`).forEach((el) => el.classList.remove('row-hover'));
    };

    const from = filteredRows.length ? this.gridPage * GRID_PAGE_SIZE + 1 : 0;
    const to = Math.min((this.gridPage + 1) * GRID_PAGE_SIZE, filteredRows.length);
    document.getElementById('grid-page-label').textContent = this.t('pageInfo', from, to, filteredRows.length);
    document.getElementById('grid-prev').disabled = this.gridPage === 0;
    document.getElementById('grid-next').disabled = (this.gridPage + 1) * GRID_PAGE_SIZE >= filteredRows.length;
  }

  renderUnified(filteredRows, headers) {
    const container = document.getElementById('unified-view-container');
    const totalPages = Math.max(1, Math.ceil(filteredRows.length / GRID_PAGE_SIZE));
    this.gridPage = Math.min(this.gridPage, totalPages - 1);
    const slice = filteredRows.slice(this.gridPage * GRID_PAGE_SIZE, (this.gridPage + 1) * GRID_PAGE_SIZE);

    if (!slice.length) {
      container.innerHTML = `<div class="empty-hint-box" style="padding:36px">${e(this.t('noRowsMatch'))}</div>`;
    } else {
      const bodyHtml = slice.map((row, rIdx) => {
        const lineNum = this.gridPage * GRID_PAGE_SIZE + rIdx + 1;
        const rowCls = row.rowStatus === 'ADDED' ? 'row-added' : row.rowStatus === 'REMOVED' ? 'row-removed' : '';
        const ha = row.headersA || this.fileA?.headers || [];
        const hb = row.headersB || this.fileB?.headers || [];
        const sym = this.gutterSymbol(row.rowStatus);

        const tds = headers.map((h, cIdx) => {
          const valA = row.rowA?.[ha.indexOf(h)] ?? '';
          const valB = row.rowB?.[hb.indexOf(h)] ?? '';
          const cmp = row.cellComparisons?.[h];
          const status = cmp?.status;
          const stCls = status === 'EXACT' ? 'cell-exact' : status === 'EQUIVALENT' ? 'cell-equiv' : status === 'DIFFERENT' ? 'cell-diff' : status === 'UNRESOLVED' ? 'cell-unres' : '';
          const focusCls = this.focusedCoord === `${rIdx}:${cIdx}` ? ' cell-focused' : '';

          let content = '';
          if (row.rowStatus === 'ADDED') content = valB === '' ? '<span class="empty-cell">—</span>' : e(valB);
          else if (row.rowStatus === 'REMOVED') content = valA === '' ? '<span class="empty-cell">—</span>' : e(valA);
          else if (status === 'DIFFERENT' || status === 'UNRESOLVED') {
            const delta = status === 'DIFFERENT' ? this.calcDelta(valA, valB, cmp?.normA, cmp?.normB) : null;
            content = `<span class="u-old">${e(valA === '' ? '∅' : valA)}</span><span class="u-arrow">→</span><span class="u-new">${e(valB === '' ? '∅' : valB)}</span>${delta ? `<span class="u-delta mono-num">${e(delta.label.split(' ')[0])}</span>` : ''}`;
          } else {
            content = valB === '' && valA === '' ? '<span class="empty-cell">—</span>' : e(valB !== '' ? valB : valA);
          }

          return `<td class="${stCls}${focusCls}" tabindex="0" data-row="${rIdx}" data-col="${cIdx}">${content}</td>`;
        }).join('');

        return `<tr class="${rowCls}" data-ridx="${rIdx}"><td class="col-idx mono-num" data-rationale="${rIdx}">${sym}${e(row.sourceLineB ?? row.sourceLineA ?? lineNum)}</td>${tds}</tr>`;
      }).join('');

      container.innerHTML = `<table class="diff-table"><thead><tr><th class="col-idx">#</th>${headers.map((h) => `<th>${e(h)}</th>`).join('')}</tr></thead><tbody>${bodyHtml}</tbody></table>`;
      container.onscroll = () => container.classList.toggle('scrolled-x', container.scrollLeft > 1);
      container.querySelectorAll('td[data-rationale]').forEach((td) => { td.onclick = () => this.openRationaleModal(slice[Number(td.dataset.rationale)]); });
      container.querySelectorAll('td[data-row]').forEach((td) => {
        const inspect = () => {
          const rIdx = Number(td.dataset.row);
          const cIdx = Number(td.dataset.col);
          const cmp = this.resolveComparisonForCell(slice[rIdx], headers[cIdx]);
          if (cmp) this.openInspector(headers[cIdx], slice[rIdx], cmp, filteredRows, headers);
        };
        td.onclick = inspect;
        td.onkeydown = (ev) => { if (ev.key === 'Enter') inspect(); };
      });
    }

    const from = filteredRows.length ? this.gridPage * GRID_PAGE_SIZE + 1 : 0;
    const to = Math.min((this.gridPage + 1) * GRID_PAGE_SIZE, filteredRows.length);
    document.getElementById('grid-page-label').textContent = this.t('pageInfo', from, to, filteredRows.length);
    document.getElementById('grid-prev').disabled = this.gridPage === 0;
    document.getElementById('grid-next').disabled = (this.gridPage + 1) * GRID_PAGE_SIZE >= filteredRows.length;
  }

  renderList(filteredRows, headers) {
    const container = document.getElementById('list-view-container');
    const items = [];
    for (const row of filteredRows) {
      if (row.rowStatus === 'ADDED' || row.rowStatus === 'REMOVED') {
        items.push({ kind: 'ROW', row, status: row.rowStatus });
        continue;
      }
      for (const h of headers) {
        const cmp = row.cellComparisons?.[h];
        if (!cmp) continue;
        if ((this.activeFilter === 'ALL' || this.changesOnly) && cmp.status === 'EXACT') continue;
        if (this.activeFilter !== 'ALL' && cmp.status !== this.activeFilter) continue;
        items.push({ kind: 'CELL', row, field: h, cmp, status: cmp.status });
      }
    }

    const totalPages = Math.max(1, Math.ceil(items.length / LIST_PAGE_SIZE));
    this.listPage = Math.min(this.listPage, totalPages - 1);
    const slice = items.slice(this.listPage * LIST_PAGE_SIZE, (this.listPage + 1) * LIST_PAGE_SIZE);

    if (!slice.length) {
      container.innerHTML = `<div class="empty-line">${e(this.t('noRowsMatch'))}</div>`;
    } else {
      container.innerHTML = slice.map((item, idx) => {
        if (item.kind === 'ROW') {
          const vals = (item.row.rowB || item.row.rowA || []).filter(Boolean).slice(0, 3).join(' · ');
          return `<article class="diff-card" data-list-idx="${idx}"><div class="diff-card-head"><div><span class="diff-card-title">${e(this.statusLabel(item.status))}</span><span class="diff-card-key mono-num">${e(item.row.key)}</span></div><span class="status-pill" data-status="${e(item.status)}">${e(this.statusLabel(item.status))}</span></div><div class="diff-val-box">${e(vals || '—')}</div></article>`;
        }
        const rawA = item.cmp.rawA ?? '';
        const rawB = item.cmp.rawB ?? '';
        const delta = item.status === 'DIFFERENT' ? this.calcDelta(rawA, rawB, item.cmp.normA, item.cmp.normB) : null;
        return `<article class="diff-card" data-list-idx="${idx}"><div class="diff-card-head"><div><span class="diff-card-title">${e(item.field)}</span><span class="diff-card-key mono-num">${e(item.row.key)}</span></div><div style="display:flex;align-items:center;gap:6px">${delta ? `<span class="delta-pill mono-num ${delta.neg ? 'neg' : 'pos'}">${e(delta.label)}</span>` : ''}<span class="status-pill" data-status="${e(item.status)}">${e(this.statusLabel(item.status))}</span></div></div><div class="diff-card-values"><div class="diff-val-box val-a mono-num">${item.cmp.diffHtmlA || e(rawA === '' ? '—' : rawA)}</div><span class="diff-arrow">→</span><div class="diff-val-box val-b mono-num">${item.cmp.diffHtmlB || e(rawB === '' ? '—' : rawB)}</div></div></article>`;
      }).join('');

      container.querySelectorAll('.diff-card').forEach((card) => {
        card.onclick = () => {
          container.querySelectorAll('.diff-card.is-selected').forEach((c) => c.classList.remove('is-selected'));
          card.classList.add('is-selected');
          const item = slice[Number(card.dataset.listIdx)];
          if (item.kind === 'ROW') this.openRationaleModal(item.row);
          else this.openInspector(item.field, item.row, item.cmp, filteredRows, headers);
        };
      });
    }

    const from = items.length ? this.listPage * LIST_PAGE_SIZE + 1 : 0;
    const to = Math.min((this.listPage + 1) * LIST_PAGE_SIZE, items.length);
    document.getElementById('grid-page-label').textContent = this.t('pageInfo', from, to, items.length);
    document.getElementById('grid-prev').disabled = this.listPage === 0;
    document.getElementById('grid-next').disabled = (this.listPage + 1) * LIST_PAGE_SIZE >= items.length;
  }

  resolveComparisonForCell(row, field) {
    let cmp = row.cellComparisons?.[field];
    if (!cmp) return null;
    if (cmp.status === 'EXACT' && (cmp.rawA === '' || cmp.rawA == null)) {
      const ha = row.headersA || this.fileA?.headers || [];
      const hb = row.headersB || this.fileB?.headers || [];
      const valA = row.rowA?.[ha.indexOf(field)] ?? '';
      const valB = row.rowB?.[hb.indexOf(field)] ?? '';
      cmp = { ...cmp, rawA: valA, rawB: valB, normA: valA, normB: valB };
    }
    return cmp;
  }

  calcDelta(a, b, normA = null, normB = null) {
    const parseNum = (v) => {
      const s = String(v ?? '').trim().replace(/\s+/g, '');
      if (!s) return null;
      let normalized = s;
      if (s.includes(',') && s.includes('.')) {
        normalized = s.lastIndexOf(',') > s.lastIndexOf('.') ? s.replace(/\./g, '').replace(',', '.') : s.replace(/,/g, '');
      } else if (s.includes(',')) {
        normalized = /^[+-]?\d+,\d{1,2}$/.test(s) ? s.replace(',', '.') : s.replace(/,/g, '');
      }
      if (!/^[+-]?\d+(\.\d+)?$/.test(normalized)) return null;
      const n = Number(normalized);
      return Number.isFinite(n) ? n : null;
    };
    const na = parseNum(normA ?? a) ?? parseNum(a);
    const nb = parseNum(normB ?? b) ?? parseNum(b);
    if (na === null || nb === null || Math.abs(na - nb) < 1e-12) return null;
    const d = nb - na;
    const neg = d < 0;
    const absD = Math.abs(d);
    const dText = `${neg ? '−' : '+'}${absD % 1 === 0 ? absD.toFixed(0) : absD.toFixed(2)}`;
    if (na !== 0) {
      const pct = (d / Math.abs(na)) * 100;
      return { label: `${dText} (${pct >= 0 ? '+' : '−'}${Math.abs(pct).toFixed(1)}%)`, neg };
    }
    return { label: dText, neg };
  }

  openInspector(field, row, cmp, rowsScope, headers) {
    const navList = [];
    for (const r of rowsScope) {
      for (const h of headers) {
        const c = r.cellComparisons?.[h];
        if (c && (c.status === 'DIFFERENT' || c.status === 'UNRESOLVED')) navList.push({ field: h, row: r, cmp: c });
      }
    }
    this.inspectList = navList;
    this.inspectCursor = navList.findIndex((i) => i.row === row && i.field === field);
    // Synchronize cell highlight & diff stepper with clicked cell in Inspector
    const locIdx = this.diffLocations.findIndex((l) => l.row === row && l.field === field);
    if (locIdx >= 0) {
      this.diffCursor = locIdx;
      const loc = this.diffLocations[locIdx];
      this.focusedCoord = `${loc.rowIdx}:${loc.colIdx}`;
      document.getElementById('diff-stepper-label').textContent = `${locIdx + 1} / ${this.diffLocations.length}`;
      document.querySelectorAll('.diff-table td.cell-focused').forEach((td) => td.classList.remove('cell-focused'));
      document.querySelectorAll(`.diff-table td[data-row="${loc.rowIdx}"][data-col="${loc.colIdx}"]`).forEach((td) => td.classList.add('cell-focused'));
    }
    this.renderInspectorContent(field, row, cmp);
    document.getElementById('inspector-drawer').hidden = false;
  }

  stepInspector(delta) {
    if (!this.inspectList.length) return;
    const len = this.inspectList.length;
    this.inspectCursor = (((this.inspectCursor < 0 ? 0 : this.inspectCursor) + delta) % len + len) % len;
    const item = this.inspectList[this.inspectCursor];
    this.renderInspectorContent(item.field, item.row, item.cmp);

    // Keep toolbar diff stepper and grid focus outline synchronized
    const locIdx = this.diffLocations.findIndex((l) => l.row === item.row && l.field === item.field);
    if (locIdx >= 0) {
      this.diffCursor = locIdx;
      const loc = this.diffLocations[locIdx];
      this.focusedCoord = `${loc.rowIdx}:${loc.colIdx}`;
      document.getElementById('diff-stepper-label').textContent = `${locIdx + 1} / ${this.diffLocations.length}`;
      document.querySelectorAll('.diff-table td.cell-focused').forEach((td) => td.classList.remove('cell-focused'));
      const targets = document.querySelectorAll(`.diff-table td[data-row="${loc.rowIdx}"][data-col="${loc.colIdx}"]`);
      targets.forEach((td) => td.classList.add('cell-focused'));
      targets[0]?.scrollIntoView({ block: 'nearest', inline: 'nearest', behavior: 'smooth' });
    }
  }

  renderInspectorContent(field, row, cmp) {
    document.getElementById('insp-field-name').textContent = field;
    document.getElementById('insp-row-key').textContent = `${this.t('detailKey')}: ${row.key}`;

    const hasNav = this.inspectList.length > 0 && this.inspectCursor >= 0;
    document.getElementById('insp-prev').hidden = !hasNav;
    document.getElementById('insp-next').hidden = !hasNav;
    document.getElementById('insp-counter').textContent = hasNav ? `${this.inspectCursor + 1} / ${this.inspectList.length}` : '';

    const pill = document.getElementById('insp-status-pill');
    pill.textContent = this.statusLabel(cmp.status);
    pill.dataset.status = cmp.status;

    const delta = cmp.status === 'DIFFERENT' ? this.calcDelta(cmp.rawA, cmp.rawB, cmp.normA, cmp.normB) : null;
    const deltaEl = document.getElementById('insp-delta');
    deltaEl.hidden = !delta;
    if (delta) {
      deltaEl.textContent = delta.label;
      deltaEl.className = `delta-pill mono-num ${delta.neg ? 'neg' : 'pos'}`;
    }

    this.inspectRawValues = { a: cmp.rawA ?? '', b: cmp.rawB ?? '' };
    for (const [side, lower] of [['A', 'a'], ['B', 'b']]) {
      const box = document.getElementById(`insp-raw-${lower}`);
      const imgUrl = cmp[`imageDataUrl${side}`];
      const rawVal = cmp[`raw${side}`] ?? '';
      const normVal = cmp[`norm${side}`] ?? '';
      if (imgUrl) {
        const place = cmp[`imagePlacement${side}`] === 'drawingAnchor' ? this.t('imageOverCells') : this.t('imageInCell');
        box.innerHTML = `<img src="${e(imgUrl)}" alt="${e(place)}"><div>${e(place)}</div>`;
      } else if (cmp[`diffHtml${side}`]) {
        box.innerHTML = cmp[`diffHtml${side}`];
      } else {
        box.textContent = rawVal === '' ? this.t('detailEmpty') : String(rawVal);
      }
      const normWrap = document.getElementById(`insp-norm-wrap-${lower}`);
      const showNorm = !imgUrl && normVal !== '' && String(normVal) !== String(rawVal);
      normWrap.hidden = !showNorm;
      if (showNorm) document.getElementById(`insp-norm-${lower}`).textContent = String(normVal);
    }

    document.getElementById('insp-reason').textContent = cmp.reason || '';
    const techRows = [
      [this.t('detailType'), cmp.type || '—'],
      [this.t('detailRule'), cmp.ruleId || '—'],
      [this.t('detailMode'), this.modeLabel(this.alignmentMode)],
      [this.t('detailLocation'), `A: ${row.sourceLineA ?? '—'} · B: ${row.sourceLineB ?? '—'}`]
    ];
    if (cmp.imageDigestA || cmp.imageDigestB) techRows.push([this.t('detailDigest'), `A: ${(cmp.imageDigestA || '—').slice(0, 12)} · B: ${(cmp.imageDigestB || '—').slice(0, 12)}`]);
    document.getElementById('insp-tech-grid').innerHTML = techRows.map(([k, v]) => `<dt>${e(k)}</dt><dd class="mono-num">${e(v)}</dd>`).join('');
  }

  openRationaleModal(row) {
    if (!row) return;
    document.getElementById('rationale-body').innerHTML = `<dl class="tech-grid"><dt>${e(this.t('detailKey'))}</dt><dd class="mono-num">${e(row.key)}</dd><dt>Status</dt><dd><span class="status-pill" data-status="${e(row.rowStatus)}">${e(this.statusLabel(row.rowStatus))}</span></dd><dt>${e(this.t('detailLocation'))}</dt><dd class="mono-num">A: ${e(row.sourceLineA ?? '—')} · B: ${e(row.sourceLineB ?? '—')}</dd><dt>${e(this.t('detailReason'))}</dt><dd>${e(row.matchRationale || '—')}</dd></dl>`;
    this.openModal('modal-rationale');
  }

  modeLabel(mode) {
    return mode === 'KEY' ? this.t('modeKey') : mode === 'POSITIONAL' ? this.t('modePositional') : this.t('modeSequence');
  }

  // ---------- EXPORT ----------
  syncExportModalUI() {
    let selected = 'csv';
    document.querySelectorAll('input[name="export-format"]').forEach((r) => {
      r.closest('.export-option').classList.toggle('active', r.checked);
      if (r.checked) selected = r.value;
    });
    document.getElementById('export-names-wrap').hidden = selected !== 'pdf' && selected !== 'merged-pdf';
  }

  executeExport() {
    if (!this.result) return;
    const format = document.querySelector('input[name="export-format"]:checked')?.value || 'csv';
    const scope = document.getElementById('export-scope').value;
    const includeNames = document.getElementById('export-include-names').checked;
    this.closeModals();

    if (format === 'csv') {
      const { headers, alignedRows } = this.result;
      const filtered = scope === 'DIFFERENCES_ONLY' ? alignedRows.filter((r) => !['EXACT', 'EQUIVALENT'].includes(r.rowStatus)) : alignedRows;
      const data = filtered.map((r) => [r.sheetA || '', r.sheetB || '', r.key, r.rowStatus, ...headers.map((h) => String(r.rowA?.[(r.headersA || this.fileA?.headers || []).indexOf(h)] ?? '')), ...headers.map((h) => String(r.rowB?.[(r.headersB || this.fileB?.headers || []).indexOf(h)] ?? ''))]);
      for (const ch of this.result.report.sheet_changes || []) data.push([ch.sheetA || '', ch.sheetB || '', ch.sheetA || ch.sheetB, `SHEET_${ch.status}`, ...Array(headers.length * 2).fill('')]);
      const csv = Papa.unparse({ fields: ['Sheet A', 'Sheet B', 'Key', 'Status', ...headers.map((h) => `${h} (A)`), ...headers.map((h) => `${h} (B)`)], data }, { escapeFormulae: /^[\s]*[=+\-@\t\r\n]/, quotes: true });
      download(`\uFEFF${csv}`, `dytava-diff-${Date.now()}.csv`, 'text/csv;charset=utf-8');
      this.toast(this.t('exportDoneCsv'));
      return;
    }

    if (format === 'json') {
      download(this.result.report, `dytava-report-${Date.now()}.json`);
      this.toast(this.t('exportDoneJson'));
      return;
    }

    if (format === 'pdf') {
      const snapshot = structuredClone(this.result.report);
      const token = crypto.randomUUID();
      const preview = window.open(`report.html#${token}`, '_blank');
      if (!preview) { this.toast(this.t('exportPopupBlocked'), 'error'); return; }
      const onMsg = (ev) => {
        if (ev.origin !== location.origin || ev.source !== preview || ev.data?.type !== 'dytava-report-ready' || ev.data.token !== token) return;
        preview.postMessage({ type: 'dytava-report-payload', token, report: snapshot, includeSourceNames: includeNames }, location.origin);
        window.removeEventListener('message', onMsg);
      };
      window.addEventListener('message', onMsg);
      setTimeout(() => window.removeEventListener('message', onMsg), 30000);
      return;
    }

    if (format === 'merged-pdf') {
      const { headers, alignedRows } = this.displayedResult();
      const sourceRows = scope === 'DIFFERENCES_ONLY' ? alignedRows.filter((r) => !['EXACT', 'EQUIVALENT'].includes(r.rowStatus)) : alignedRows;
      const truncated = sourceRows.length > MAX_MERGED_PDF_ROWS;
      const rows = sourceRows.slice(0, MAX_MERGED_PDF_ROWS).map((row) => {
        const cells = {};
        const ha = row.headersA || this.fileA?.headers || [];
        const hb = row.headersB || this.fileB?.headers || [];
        for (const h of headers) {
          const cmp = row.cellComparisons?.[h];
          cells[h] = { a: row.rowA?.[ha.indexOf(h)] ?? '', b: row.rowB?.[hb.indexOf(h)] ?? '', status: cmp?.status || row.rowStatus, imgA: cmp?.imageDataUrlA || null, imgB: cmp?.imageDataUrlB || null };
        }
        return { status: row.rowStatus, statusLabel: this.statusLabel(row.rowStatus), cells };
      });
      const sum = this.displayedResult().summary;
      const payload = {
        title: this.settings.lang === 'en' ? 'Merged A/B Diff Table' : 'Bảng đối chiếu hợp nhất A/B',
        labelA: includeNames ? (this.fileA?.name || 'A') : 'Source A',
        labelB: includeNames ? (this.fileB?.name || 'B') : 'Source B',
        scopeLabel: scope === 'DIFFERENCES_ONLY' ? this.t('exportScopeDiff') : this.t('exportScopeFull'),
        generatedAt: new Date().toLocaleString(this.settings.lang === 'en' ? 'en-US' : 'vi-VN'),
        modeLabel: this.modeLabel(this.alignmentMode),
        statusHeader: this.settings.lang === 'en' ? 'Status' : 'Trạng thái',
        emptyLabel: this.t('noRowsMatch'),
        summary: { total: sum.total_cells_checked || 0, exact: sum.exact || 0, equivalent: sum.equivalent || 0, different: sum.different || 0, unresolved: sum.unresolved || 0, added: sum.added_rows || 0, removed: sum.removed_rows || 0 },
        headers, rows, truncated,
        truncatedNote: this.settings.lang === 'en' ? `Showing first ${MAX_MERGED_PDF_ROWS} of ${sourceRows.length} rows.` : `Hiển thị ${MAX_MERGED_PDF_ROWS} / ${sourceRows.length} dòng đầu tiên.`
      };
      const token = crypto.randomUUID();
      const preview = window.open(`merged-report.html#${token}`, '_blank');
      if (!preview) { this.toast(this.t('exportPopupBlocked'), 'error'); return; }
      const onMsg = (ev) => {
        if (ev.origin !== location.origin || ev.source !== preview || ev.data?.type !== 'dytava-merged-ready' || ev.data.token !== token) return;
        preview.postMessage({ type: 'dytava-merged-payload', token, payload }, location.origin);
        window.removeEventListener('message', onMsg);
      };
      window.addEventListener('message', onMsg);
      setTimeout(() => window.removeEventListener('message', onMsg), 30000);
    }
  }

  // ---------- HISTORY, PRESETS, SETTINGS ----------
  async renderHistoryView() {
    const listEl = document.getElementById('history-list');
    const clearBtn = document.getElementById('btn-history-clear');
    const delBox = document.getElementById('history-last-deleted');
    const pagEl = document.getElementById('history-pagination');

    const lastDel = getLastDeletion();
    delBox.hidden = !lastDel;
    if (lastDel) delBox.textContent = `${this.t('historyLastDeleted')}: ${lastDel.labelA} → ${lastDel.labelB} (${formatRelativeDate(lastDel.deletedAt, this.settings.lang)})`;

    const all = await this.historyStore.list();
    clearBtn.hidden = all.length === 0;
    clearBtn.onclick = () => this.confirm(this.t('historyConfirmClear'), async () => {
      await this.historyStore.clearAll();
      this.historyPage = 1;
      this.renderHistoryView();
    });

    if (!all.length) {
      listEl.innerHTML = `<div class="empty-line">${e(this.t('historyEmpty'))}</div>`;
      pagEl.hidden = true;
      return;
    }
    const totalPages = Math.max(1, Math.ceil(all.length / HISTORY_PAGE_SIZE));
    this.historyPage = Math.min(this.historyPage, totalPages);
    const start = (this.historyPage - 1) * HISTORY_PAGE_SIZE;
    const slice = all.slice(start, start + HISTORY_PAGE_SIZE);
    listEl.innerHTML = slice.map((item) => this.renderRecentCardHtml(item, true)).join('');
    this.bindRecentCardActions(listEl, slice);

    pagEl.hidden = totalPages <= 1;
    document.getElementById('hist-page-label').textContent = this.t('pageInfo', start + 1, Math.min(start + HISTORY_PAGE_SIZE, all.length), all.length);
    const prev = document.getElementById('hist-prev');
    const next = document.getElementById('hist-next');
    prev.disabled = this.historyPage <= 1;
    next.disabled = this.historyPage >= totalPages;
    prev.onclick = () => { this.historyPage--; this.renderHistoryView(); };
    next.onclick = () => { this.historyPage++; this.renderHistoryView(); };
  }

  bindPresetsEvents() {
    document.getElementById('btn-test-policy').onclick = () => {
      const a = document.getElementById('test-val-a').value;
      const b = document.getElementById('test-val-b').value;
      const type = document.getElementById('test-val-type').value || null;
      const cmp = new CompareEngine(this.policy).compareCells(a, b, 'test', type);
      const out = document.getElementById('policy-test-result');
      out.hidden = false;
      out.innerHTML = `<div style="display:flex;align-items:center;gap:8px;margin-bottom:6px"><span class="status-pill" data-status="${e(cmp.status)}">${e(this.statusLabel(cmp.status))}</span><code>${e(cmp.ruleId)}</code></div><div style="color:var(--text-secondary)">${e(cmp.reason)}</div>`;
    };
  }

  renderPresetsView() {
    const cardsEl = document.getElementById('presets-cards');
    const guideEl = document.getElementById('verdict-guide');
    if (!cardsEl || !guideEl) return;
    const activeId = matchPresetId(this.policy);
    cardsEl.innerHTML = RULE_PRESETS.map((p) => {
      const isAct = p.id === activeId;
      return `<div class="preset-card ${isAct ? 'active' : ''}"><div><div class="preset-title">${e(p.title[this.settings.lang])}</div><div class="preset-desc">${e(p.subtitle[this.settings.lang])}</div><div class="preset-tags">${p.tags[this.settings.lang].map((tag) => `<span class="preset-tag">${e(tag)}</span>`).join('')}</div></div><button type="button" class="btn ${isAct ? 'btn-outline' : 'btn-primary'} btn-xs" data-preset-id="${e(p.id)}">${e(isAct ? this.t('presetActive') : this.t('presetApply'))}</button></div>`;
    }).join('');
    cardsEl.querySelectorAll('[data-preset-id]').forEach((btn) => {
      btn.onclick = () => {
        const preset = findPreset(btn.dataset.presetId);
        if (!preset) return;
        this.policy = { ...preset.policy };
        this.settings.policy = { ...this.policy };
        saveSettings(this.settings);
        this.syncPolicyControlsFromState();
        this.renderPresetsView();
        this.toast(this.t('presetApplied', preset.title[this.settings.lang]));
      };
    });
    guideEl.innerHTML = [['EXACT', 'verdictExactDesc'], ['EQUIVALENT', 'verdictEquivDesc'], ['DIFFERENT', 'verdictDiffDesc'], ['UNRESOLVED', 'verdictUnresDesc']]
      .map(([st, key]) => `<div class="verdict-card"><span class="status-pill" data-status="${st}">${e(this.statusLabel(st))}</span><p>${e(this.t(key))}</p></div>`).join('');
  }

  bindSettingsEvents() {
    document.getElementById('set-lang').onchange = (ev) => { this.settings.lang = ev.target.value; saveSettings(this.settings); this.applyTranslations(); };
    document.getElementById('set-theme').onchange = (ev) => { this.settings.theme = ev.target.value; saveSettings(this.settings); this.applyTheme(); };
    document.getElementById('set-default-mode').onchange = (ev) => { this.settings.defaultMode = ev.target.value; this.alignmentMode = ev.target.value; saveSettings(this.settings); this.updateConfigUI(); };
    document.getElementById('set-auto-save').onchange = (ev) => { this.settings.autoSaveHistory = ev.target.checked; saveSettings(this.settings); };
    document.getElementById('set-open-rules').onclick = () => { this.syncPolicyControlsFromState(); this.openModal('modal-rules'); };
    document.getElementById('set-clear-data').onclick = () => this.confirm(this.t('settingsClearConfirm'), async () => {
      await this.historyStore.clearAll();
      this.settings = { lang: this.settings.lang, theme: 'light', defaultMode: 'ORDERED_SEQUENCE', autoSaveHistory: true, policy: { ...DEFAULT_POLICY } };
      this.policy = { ...DEFAULT_POLICY };
      this.alignmentMode = 'ORDERED_SEQUENCE';
      saveSettings(this.settings);
      this.applyTheme();
      this.syncPolicyControlsFromState();
      this.renderSettingsView();
      this.renderHomeRecent();
    });
  }

  updateRulesSummary() {
    const el = document.getElementById('set-rules-summary');
    if (!el) return;
    const p = this.policy;
    const en = this.settings.lang === 'en';
    const parts = [p.case_sensitive_text ? (en ? 'Case sensitive' : 'Phân biệt hoa/thường') : (en ? 'Ignore case' : 'Bỏ qua hoa/thường')];
    if (p.trim_text) parts.push(en ? 'Trim spaces' : 'Bỏ khoảng trắng');
    if (p.preserve_leading_zeros) parts.push(en ? 'Keep leading zeros' : 'Giữ số 0 đầu');
    if (Number(p.tolerance_abs) > 0) parts.push(`±${p.tolerance_abs}`);
    el.textContent = parts.join(' · ');
  }

  async renderSettingsView() {
    document.getElementById('set-lang').value = this.settings.lang;
    document.getElementById('set-theme').value = this.settings.theme;
    document.getElementById('set-default-mode').value = this.settings.defaultMode;
    document.getElementById('set-auto-save').checked = this.settings.autoSaveHistory;
    this.updateRulesSummary();
    document.getElementById('set-storage-usage').textContent = formatBytes(await this.historyStore.getUsageBytes());
  }

  toast(text, type = 'info') {
    const container = document.getElementById('toast-container');
    const el = document.createElement('div');
    el.className = `toast ${type === 'error' ? 'toast-error' : type === 'warning' ? 'toast-warning' : ''}`;
    el.textContent = text;
    container.appendChild(el);
    setTimeout(() => el.remove(), 4000);
  }
}

document.addEventListener('DOMContentLoaded', () => {
  window.dytavaApp = new DytavaApp();
});
