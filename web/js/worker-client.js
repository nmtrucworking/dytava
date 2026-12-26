export class ComparisonWorker {
  constructor() {
    this.pending = new Map();
  }

  call(data) {
    if (!this.worker) {
      this.worker = new Worker(new URL('./compare-worker.js', import.meta.url), { type: 'module' });
      this.worker.onmessage = ({ data: msg }) => {
        const pending = this.pending.get(msg.id);
        if (!pending) return;
        clearTimeout(pending.timer);
        this.pending.delete(msg.id);
        msg.error ? pending.reject(new Error(msg.error)) : pending.resolve(msg.result);
      };
      this.worker.onerror = () => this.reset('Bộ xử lý gặp lỗi. Vui lòng thử lại.');
    }
    const id = crypto.randomUUID();
    return new Promise((resolve, reject) => {
      const timer = setTimeout(() => this.reset('Tệp xử lý quá 30 giây. Vui lòng chọn tệp nhỏ hơn.'), 30000);
      this.pending.set(id, { resolve, reject, timer });
      this.worker.postMessage({ ...data, id });
    });
  }

  cancel(reason = 'Đã hủy xử lý.') {
    if (!this.worker && this.pending.size === 0) return;
    this.reset(reason);
  }

  reset(reason) {
    this.worker?.terminate();
    this.worker = null;
    for (const pending of this.pending.values()) {
      clearTimeout(pending.timer);
      pending.reject(new Error(reason));
    }
    this.pending.clear();
  }
}
