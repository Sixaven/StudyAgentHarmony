import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { ResetJournal, ResetIntent, parseResetIntent } from './ResetJournal';
export class DeviceResetJournal implements ResetJournal {
  private context: common.UIAbilityContext;
  private storage: preferences.Preferences | null = null;
  constructor(context: common.UIAbilityContext) {
    this.context = context;
  }
  private getStorage(): preferences.Preferences {
    if (this.storage === null) {
      try {
        this.storage = preferences.getPreferencesSync(this.context, {
          name: 'debug_reset_journal',
        });
      } catch {
        throw new Error('设备重置存储不可用。');
      }
    }
    return this.storage;
  }
  read(): ResetIntent | null {
    try {
      const value = this.getStorage().getSync('active', '');
      if (value === '') {
        return null;
      }
      if (typeof value !== 'string') {
        throw new Error('记录类型无效。');
      }
      return parseResetIntent(value as string);
    } catch {
      throw new Error('无法读取重置记录，普通写入保持暂停。');
    }
  }
  save(intent: ResetIntent): void {
    const verified = parseResetIntent(JSON.stringify(intent));
    try {
      const storage = this.getStorage();
      storage.putSync('active', JSON.stringify(verified));
      storage.flushSync();
    } catch {
      throw new Error('无法保存重置记录，尚未请求后端。');
    }
  }
  clear(): void {
    try {
      const storage = this.getStorage();
      storage.deleteSync('active');
      storage.flushSync();
    } catch {
      throw new Error('无法持久清理重置记录，请继续完成本地清理。');
    }
  }
}
