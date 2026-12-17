/**
 * 空间造物局 - 撤销/重做历史栈
 * 基于快照字符串实现，记录容量有限，避免内存无限增长
 */
export class LayoutHistory {
  private snapshots: string[] = [];
  private index: number = 0;
  private capacity: number;

  constructor(initial: string, capacity: number) {
    this.capacity = capacity > 0 ? capacity : 60;
    this.snapshots = [initial];
    this.index = 0;
  }

  /** 记录一次新状态；与当前状态相同则忽略。返回是否真正入栈 */
  record(next: string): boolean {
    if (next === this.snapshots[this.index]) {
      return false;
    }
    // 丢弃撤销点之后的重做分支
    this.snapshots = this.snapshots.slice(0, this.index + 1);
    this.snapshots.push(next);
    if (this.snapshots.length > this.capacity) {
      this.snapshots.shift();
    }
    this.index = this.snapshots.length - 1;
    return true;
  }

  canUndo(): boolean {
    return this.index > 0;
  }

  canRedo(): boolean {
    return this.index < this.snapshots.length - 1;
  }

  /** 撤销：返回上一个快照；不可撤销时抛异常 */
  undo(): string {
    if (!this.canUndo()) {
      throw new Error('没有可撤销的操作');
    }
    this.index = this.index - 1;
    return this.snapshots[this.index];
  }

  /** 重做：返回下一个快照；不可重做时抛异常 */
  redo(): string {
    if (!this.canRedo()) {
      throw new Error('没有可重做的操作');
    }
    this.index = this.index + 1;
    return this.snapshots[this.index];
  }

  current(): string {
    return this.snapshots[this.index];
  }

  /** 历史记录总数 */
  size(): number {
    return this.snapshots.length;
  }

  /** 当前指针位置 */
  position(): number {
    return this.index;
  }

  /** 用新的初始快照重置历史（例如切换到另一份方案） */
  reset(initial: string): void {
    this.snapshots = [initial];
    this.index = 0;
  }
}
