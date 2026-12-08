import { inputMethodEngine, InputMethodExtensionContext } from '@kit.IMEKit';
import { display } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { voiceService } from './VoiceService';

const DOMAIN = 0x0001;
const TAG = 'HishIME';

// Panel heights in vp (converted to px via display.densityPixels)
export const EXPANDED_HEIGHT_VP = 248;
export const COLLAPSED_HEIGHT_VP = 72;

export class KeyboardService {
  private inputMethodAbility: inputMethodEngine.InputMethodAbility = inputMethodEngine.getInputMethodAbility();
  private inputClient: inputMethodEngine.InputClient | undefined = undefined;
  private keyboardController: inputMethodEngine.KeyboardController | undefined = undefined;
  private panel: inputMethodEngine.Panel | undefined = undefined;
  private context: InputMethodExtensionContext | undefined = undefined;
  private collapsed: boolean = false;

  private onInputStopCallback = (): void => {
    hilog.info(DOMAIN, TAG, 'inputStop');
    this.onDestroy();
  };

  onCreate(context: InputMethodExtensionContext): void {
    this.context = context;
    hilog.info(DOMAIN, TAG, 'KeyboardService onCreate');

    this.inputMethodAbility.on('inputStart', (kbController: inputMethodEngine.KeyboardController, inputClient: inputMethodEngine.InputClient) => {
      this.keyboardController = kbController;
      this.inputClient = inputClient;
      hilog.info(DOMAIN, TAG, 'inputStart bound');
    });

    this.inputMethodAbility.on('inputStop', this.onInputStopCallback);

    this.createPanel(context);
  }

  private getPanelSizePx(heightVp: number): [number, number] {
    try {
      const d = display.getDefaultDisplaySync();
      const density = d.densityPixels > 0 ? d.densityPixels : 3;
      const targetH = Math.min(Math.round(heightVp * density), Math.floor(d.height * 0.52));
      return [d.width, targetH];
    } catch (_e) {
      return [1600, Math.round(heightVp * 3)];
    }
  }

  private createPanel(context: InputMethodExtensionContext): void {
    const panelInfo: inputMethodEngine.PanelInfo = {
      type: inputMethodEngine.PanelType.SOFT_KEYBOARD,
      flag: inputMethodEngine.PanelFlag.FLG_FIXED
    };

    this.inputMethodAbility.createPanel(context, panelInfo).then((panel: inputMethodEngine.Panel) => {
      this.panel = panel;
      const size = this.getPanelSizePx(this.collapsed ? COLLAPSED_HEIGHT_VP : EXPANDED_HEIGHT_VP);
      hilog.info(DOMAIN, TAG, 'createPanel ok, resizing to %{public}dx%{public}d', size[0], size[1]);
      return panel.resize(size[0], size[1]).then(() => {
        return panel.setUiContent('pages/Keyboard');
      }).then(() => {
        return panel.show();
      });
    }).catch((err: BusinessError) => {
      hilog.error(DOMAIN, TAG, 'createPanel failed: %{public}d %{public}s', err.code, err.message);
    });
  }

  setCollapsed(collapsed: boolean): void {
    this.collapsed = collapsed;
    if (!this.panel) {
      return;
    }
    const size = this.getPanelSizePx(collapsed ? COLLAPSED_HEIGHT_VP : EXPANDED_HEIGHT_VP);
    this.panel.resize(size[0], size[1]).catch((err: BusinessError) => {
      hilog.error(DOMAIN, TAG, 'resize failed: %{public}d %{public}s', err.code, err.message);
    });
  }

  onDestroy(): void {
    hilog.info(DOMAIN, TAG, 'KeyboardService onDestroy');
    voiceService.destroy();
    if (this.panel && this.context) {
      this.inputMethodAbility.destroyPanel(this.panel).catch((err: BusinessError) => {
        hilog.error(DOMAIN, TAG, 'destroyPanel failed: %{public}d', err.code);
      });
      this.panel = undefined;
    }
    this.inputMethodAbility.off('inputStart');
    this.inputMethodAbility.off('inputStop', this.onInputStopCallback);
  }

  insertText(text: string): void {
    if (!this.inputClient) {
      return;
    }
    this.inputClient.insertText(text).catch((err: BusinessError) => {
      hilog.error(DOMAIN, TAG, 'insertText failed: %{public}d %{public}s', err.code, err.message);
    });
  }

  sendEnter(): void {
    if (!this.inputClient) {
      return;
    }
    this.inputClient.insertText('\r').catch((err: BusinessError) => {
      hilog.error(DOMAIN, TAG, 'sendEnter failed: %{public}d %{public}s', err.code, err.message);
    });
  }

  sendCommand(cmd: string, withEnter: boolean): void {
    if (!this.inputClient) {
      return;
    }
    const payload = withEnter ? cmd + '\r' : cmd;
    this.inputClient.insertText(payload).catch((err: BusinessError) => {
      hilog.error(DOMAIN, TAG, 'sendCommand failed: %{public}d %{public}s', err.code, err.message);
    });
  }

  deleteForward(): void {
    if (!this.inputClient) {
      return;
    }
    this.inputClient.deleteForward(1).catch((err: BusinessError) => {
      hilog.error(DOMAIN, TAG, 'deleteForward failed: %{public}d %{public}s', err.code, err.message);
    });
  }

  moveCursor(direction: number): void {
    if (!this.inputClient) {
      return;
    }
    this.inputClient.moveCursor(direction).catch((err: BusinessError) => {
      hilog.error(DOMAIN, TAG, 'moveCursor failed: %{public}d %{public}s', err.code, err.message);
    });
  }

  hideKeyboard(): void {
    if (this.keyboardController) {
      this.keyboardController.hide().catch((err: BusinessError) => {
        hilog.error(DOMAIN, TAG, 'hide failed: %{public}d', err.code);
      });
    }
  }
}

export const keyboardService = new KeyboardService();
