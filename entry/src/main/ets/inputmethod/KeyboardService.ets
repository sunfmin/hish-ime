import { inputMethod, inputMethodEngine, InputMethodExtensionContext } from '@kit.IMEKit';
import { display } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { voiceService } from './VoiceService';

const DOMAIN = 0x0001;
const TAG = 'HishIME';
// SGR mouse-wheel reports at cell 1,1 (button 64 = up, 65 = down).
const WHEEL_UP = '\x1b[<64;1;1M';
const WHEEL_DOWN = '\x1b[<65;1;1M';
// See enqueue / scrollWheel.
const CLIENT_GAP_MS = 30;
const WHEEL_FLUSH_MS = 150;
const WHEEL_MAX_PER_SEND = 6;

// Expanded panel layout, in vp. The page (Keyboard.ets) lays out a header and
// five key rows with these sizes; the window height is derived from the same
// numbers so the two cannot drift apart.
export interface PanelLayout {
  keyH: number;
  rowGap: number;
  padBottom: number;
}
export const PANEL_HEADER_H_VP = 30;
export const PANEL_PAD_TOP_VP = 4;
const KEY_ROWS = 5; // tabs + 3 key rows + bottom row; each is one gap below the one above
// Floating follows the system keyboard; docked is compacter, as it spans the
// full width and takes screen height from the terminal.
export const FLOAT_LAYOUT: PanelLayout = { keyH: 43, rowGap: 13, padBottom: 10 };
export const DOCKED_LAYOUT: PanelLayout = { keyH: 38, rowGap: 8, padBottom: 12 };

function expandedHeightVp(l: PanelLayout): number {
  return PANEL_PAD_TOP_VP + PANEL_HEADER_H_VP + KEY_ROWS * (l.rowGap + l.keyH) + l.padBottom;
}

// Docked (FLG_FIXED) heights in vp
export const DOCKED_EXPANDED_H_VP = expandedHeightVp(DOCKED_LAYOUT);
export const DOCKED_COLLAPSED_H_VP = 72;

// Floating (FLG_FLOATING) dimensions in vp
export const FLOAT_WIDTH_VP = 490;
export const FLOAT_EXPANDED_H_VP = expandedHeightVp(FLOAT_LAYOUT);
export const FLOAT_COLLAPSED_H_VP = 96;

export class KeyboardService {
  private inputMethodAbility: inputMethodEngine.InputMethodAbility = inputMethodEngine.getInputMethodAbility();
  private inputClient: inputMethodEngine.InputClient | undefined = undefined;
  private keyboardController: inputMethodEngine.KeyboardController | undefined = undefined;
  private panel: inputMethodEngine.Panel | undefined = undefined;
  private context: InputMethodExtensionContext | undefined = undefined;

  private collapsed: boolean = false;
  private floating: boolean = true;
  private floatX: number = -1;
  private floatY: number = -1;
  private currentW: number = 0;
  private currentH: number = 0;
  private movingInFlight: boolean = false;
  private pendingMove: [number, number] | undefined = undefined;
  // Wheel-ups sent and not yet scrolled back: while > 0 the pane is probably in
  // tmux copy mode, where typed keys go to tmux instead of the program.
  private scrolledUp: number = 0;

  private onInputStopCallback = (): void => {
    hilog.info(DOMAIN, TAG, 'inputStop');
    this.onDestroy();
  };

  isFloating(): boolean {
    return this.floating;
  }

  getDensity(): number {
    try {
      const d = display.getDefaultDisplaySync();
      return d.densityPixels > 0 ? d.densityPixels : 3;
    } catch (_e) {
      return 3;
    }
  }

  private getScreenSize(): [number, number, number] {
    try {
      const d = display.getDefaultDisplaySync();
      const density = d.densityPixels > 0 ? d.densityPixels : 3;
      return [d.width, d.height, density];
    } catch (_e) {
      return [1600, 2560, 3];
    }
  }

  private computeTargetSize(): [number, number] {
    const scr = this.getScreenSize();
    const scrW = scr[0];
    const scrH = scr[1];
    const density = scr[2];

    if (this.floating) {
      const w = Math.min(Math.round(FLOAT_WIDTH_VP * density), Math.floor(scrW * 0.94));
      const hVp = this.collapsed ? FLOAT_COLLAPSED_H_VP : FLOAT_EXPANDED_H_VP;
      const h = Math.min(Math.round(hVp * density), Math.floor(scrH * 0.50));
      return [w, h];
    } else {
      const hVp = this.collapsed ? DOCKED_COLLAPSED_H_VP : DOCKED_EXPANDED_H_VP;
      const h = Math.min(Math.round(hVp * density), Math.floor(scrH * 0.52));
      return [scrW, h];
    }
  }

  private clampFloatPosition(x: number, y: number, w: number, h: number): [number, number] {
    const scr = this.getScreenSize();
    const scrW = scr[0];
    const scrH = scr[1];
    const density = scr[2];
    const topMargin = Math.round(36 * density);
    const bottomMargin = Math.round(16 * density);
    const maxX = Math.max(0, scrW - w);
    const maxY = Math.max(topMargin, scrH - h - bottomMargin);
    const cx = Math.max(0, Math.min(Math.round(x), maxX));
    const cy = Math.max(topMargin, Math.min(Math.round(y), maxY));
    return [cx, cy];
  }

  getFloatPosPx(): [number, number] {
    return [this.floatX, this.floatY];
  }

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

  private createPanel(context: InputMethodExtensionContext): void {
    const panelInfo: inputMethodEngine.PanelInfo = {
      type: inputMethodEngine.PanelType.SOFT_KEYBOARD,
      flag: this.floating ? inputMethodEngine.PanelFlag.FLG_FLOATING : inputMethodEngine.PanelFlag.FLG_FIXED
    };

    this.inputMethodAbility.createPanel(context, panelInfo).then((panel: inputMethodEngine.Panel) => {
      this.panel = panel;
      const scr = this.getScreenSize();
      const size = this.computeTargetSize();
      this.currentW = size[0];
      this.currentH = size[1];

      if (this.floatX < 0 || this.floatY < 0) {
        // Default floating position: centered horizontally, near lower area above tmux bar
        const initX = Math.floor((scr[0] - this.currentW) / 2);
        const initY = Math.floor(scr[1] - this.currentH - Math.round(140 * scr[2]));
        const clamped = this.clampFloatPosition(initX, initY, this.currentW, this.currentH);
        this.floatX = clamped[0];
        this.floatY = clamped[1];
      }

      hilog.info(DOMAIN, TAG, 'createPanel floating=%{public}s size=%{public}dx%{public}d pos=%{public}d,%{public}d',
        String(this.floating), this.currentW, this.currentH, this.floatX, this.floatY);

      return panel.resize(this.currentW, this.currentH).then(() => {
        if (this.floating) {
          return panel.moveTo(this.floatX, this.floatY);
        }
        return Promise.resolve();
      }).then(() => {
        return panel.setUiContent('pages/Keyboard');
      }).then(() => {
        return panel.show();
      });
    }).catch((err: BusinessError) => {
      hilog.error(DOMAIN, TAG, 'createPanel failed: %{public}d %{public}s', err.code, err.message);
    });
  }

  private applyGeometry(): void {
    if (!this.panel) {
      return;
    }
    const size = this.computeTargetSize();
    const prevH = this.currentH;
    this.currentW = size[0];
    this.currentH = size[1];

    this.panel.resize(this.currentW, this.currentH).then(() => {
      if (this.floating && this.panel) {
        // Keep bottom edge roughly anchored when collapsing/expanding
        const deltaH = prevH - this.currentH;
        const clamped = this.clampFloatPosition(this.floatX, this.floatY + deltaH, this.currentW, this.currentH);
        this.floatX = clamped[0];
        this.floatY = clamped[1];
        return this.panel.moveTo(this.floatX, this.floatY);
      }
      return Promise.resolve();
    }).catch((err: BusinessError) => {
      hilog.error(DOMAIN, TAG, 'applyGeometry failed: %{public}d %{public}s', err.code, err.message);
    });
  }

  setCollapsed(collapsed: boolean): void {
    this.collapsed = collapsed;
    this.applyGeometry();
  }

  setFloating(floating: boolean): void {
    if (this.floating === floating) {
      return;
    }
    this.floating = floating;
    if (!this.panel) {
      return;
    }
    try {
      this.panel.changeFlag(floating ? inputMethodEngine.PanelFlag.FLG_FLOATING : inputMethodEngine.PanelFlag.FLG_FIXED);
    } catch (e) {
      const err = e as BusinessError;
      hilog.error(DOMAIN, TAG, 'changeFlag failed: %{public}d %{public}s', err.code, err.message);
    }
    const scr = this.getScreenSize();
    const size = this.computeTargetSize();
    this.currentW = size[0];
    this.currentH = size[1];
    if (floating) {
      const clamped = this.clampFloatPosition(
        this.floatX < 0 ? Math.floor((scr[0] - this.currentW) / 2) : this.floatX,
        this.floatY < 0 ? Math.floor(scr[1] - this.currentH - Math.round(140 * scr[2])) : this.floatY,
        this.currentW,
        this.currentH
      );
      this.floatX = clamped[0];
      this.floatY = clamped[1];
    }
    this.panel.resize(this.currentW, this.currentH).then(() => {
      if (this.floating && this.panel) {
        return this.panel.moveTo(this.floatX, this.floatY);
      }
      return Promise.resolve();
    }).catch((err: BusinessError) => {
      hilog.error(DOMAIN, TAG, 'setFloating geometry failed: %{public}d %{public}s', err.code, err.message);
    });
  }

  moveFloatingTo(x: number, y: number): void {
    if (!this.floating || !this.panel) {
      return;
    }
    const clamped = this.clampFloatPosition(x, y, this.currentW, this.currentH);
    this.floatX = clamped[0];
    this.floatY = clamped[1];
    if (this.movingInFlight) {
      this.pendingMove = clamped;
      return;
    }
    this.dispatchMove(clamped[0], clamped[1]);
  }

  private dispatchMove(x: number, y: number): void {
    if (!this.panel) {
      return;
    }
    this.movingInFlight = true;
    this.panel.moveTo(x, y).then(() => {
      this.movingInFlight = false;
      if (this.pendingMove) {
        const next = this.pendingMove;
        this.pendingMove = undefined;
        this.dispatchMove(next[0], next[1]);
      }
    }).catch((err: BusinessError) => {
      this.movingInFlight = false;
      this.pendingMove = undefined;
      hilog.error(DOMAIN, TAG, 'moveTo failed: %{public}d %{public}s', err.code, err.message);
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

  // HiSH's terminal (xterm.js) does not take our text as it comes: it diffs its
  // hidden textarea, sending newValue.replace(oldValue, '') once its own
  // setTimeout(0) runs, and the textarea is only emptied on blur or a real
  // Enter / Ctrl-C keydown, so everything we insert piles up in it.
  // - One client call at a time, with a gap, or xterm folds two of them into
  //   one diff and sends the second twice. So every call goes through a queue.
  // - If an insert ever lands mid-field, xterm re-sends the whole field,
  //   replaying every earlier key and wheel event (seen: a 4159-byte field,
  //   314 wheel events, re-sent on each key; tmux then needed minutes of CPU).
  //   We cannot move HiSH's caret (selectByRange does nothing in ArkWeb), so
  //   keep the field small: scrolling is coalesced and capped, and Enter is a
  //   real key event, which makes xterm empty the field.
  private queue: Promise<void> = Promise.resolve();

  private enqueue(what: string, op: (client: inputMethodEngine.InputClient) => Promise<void>): void {
    const client = this.inputClient;
    if (!client) {
      return;
    }
    this.queue = this.queue
      .then(() => op(client))
      .catch((err: BusinessError) => {
        hilog.error(DOMAIN, TAG, '%{public}s failed: %{public}d %{public}s', what, err.code, err.message);
      })
      .then(() => new Promise<void>((resolve) => setTimeout(resolve, CLIENT_GAP_MS)));
  }

  private send(what: string, text: string): void {
    this.enqueue(what, async (client) => {
      await client.insertText(text);
    });
  }

  // Scroll the terminal by sending SGR mouse-wheel reports (button 64 = up,
  // 65 = down) at cell 1,1. HiSH swallows finger swipes, but passes these bytes
  // on like any other input; tmux (mouse on) turns a wheel-up into copy mode on
  // the pane under the pointer and leaves it again at the bottom.
  // A frantic swipe asks for dozens of steps a second; each wheel event costs
  // tmux a full copy-mode redraw on the slow VM and ten characters in HiSH's
  // field. So steps are summed and sent at most every WHEEL_FLUSH_MS, at most
  // WHEEL_MAX_PER_SEND at a time; the rest of a burst is dropped.
  private pendingWheel: number = 0; // > 0 up, < 0 down
  private wheelTimer: number | undefined = undefined;

  scrollWheel(up: boolean, count: number): void {
    if (count <= 0) {
      return;
    }
    this.pendingWheel += up ? count : -count;
    if (this.wheelTimer === undefined) {
      this.flushWheel();
      this.wheelTimer = setInterval(() => this.flushWheel(), WHEEL_FLUSH_MS);
    }
  }

  private flushWheel(): void {
    const net = Math.max(-WHEEL_MAX_PER_SEND, Math.min(WHEEL_MAX_PER_SEND, this.pendingWheel));
    this.pendingWheel = 0;
    if (net === 0) {
      clearInterval(this.wheelTimer);
      this.wheelTimer = undefined;
      return;
    }
    const up = net > 0;
    const count = Math.abs(net);
    this.scrolledUp = up ? this.scrolledUp + count : Math.max(0, this.scrolledUp - count);
    this.send('scrollWheel', (up ? WHEEL_UP : WHEEL_DOWN).repeat(count));
  }

  // Before any key: if the user scrolled up, scroll back to the bottom first, so
  // tmux leaves copy mode (it was entered with -e) and the key reaches the
  // program. Two extra wheel-downs cover tmux's own rounding; outside copy mode
  // tmux discards a wheel-down, so they are harmless.
  private leaveScrollback(): string {
    this.pendingWheel = 0;
    if (this.scrolledUp === 0) {
      return '';
    }
    const n = this.scrolledUp + 2;
    this.scrolledUp = 0;
    return WHEEL_DOWN.repeat(n);
  }

  insertText(text: string): void {
    this.send('insertText', this.leaveScrollback() + text);
  }

  // A real Enter key event, not '\r' text: xterm sends '\r' for it and also
  // empties its field (see enqueue).
  sendEnter(): void {
    const exit = this.leaveScrollback();
    if (exit) {
      this.send('leaveScrollback', exit);
    }
    this.enqueue('sendEnter', async (client) => {
      await client.sendKeyFunction(inputMethodEngine.ENTER_KEY_TYPE_UNSPECIFIED);
    });
  }

  sendCommand(cmd: string, withEnter: boolean): void {
    this.send('sendCommand', this.leaveScrollback() + (withEnter ? cmd + '\r' : cmd));
  }

  deleteForward(): void {
    const exit = this.leaveScrollback();
    if (exit) {
      this.send('leaveScrollback', exit);
    }
    this.enqueue('deleteForward', async (client) => {
      await client.deleteForward(1);
    });
  }

  moveCursor(direction: number): void {
    const exit = this.leaveScrollback();
    if (exit) {
      this.send('leaveScrollback', exit);
    }
    this.enqueue('moveCursor', async (client) => {
      await client.moveCursor(direction);
    });
  }

  // Switch to the next enabled input method (wrapping around), so the user can
  // leave this keyboard without going through Settings. The framework only lets
  // the current input method call switchInputMethod, which is us.
  async switchToNextInputMethod(): Promise<void> {
    try {
      const current = inputMethod.getCurrentInputMethod();
      const enabled = await inputMethod.getSetting().getInputMethods(true);
      if (!enabled.some((p: inputMethod.InputMethodProperty) => p.name !== current.name)) {
        hilog.warn(DOMAIN, TAG, 'switchToNextInputMethod: no other enabled input method');
        return;
      }
      // Stable order, so repeated taps cycle through every enabled input method.
      enabled.sort((a: inputMethod.InputMethodProperty, b: inputMethod.InputMethodProperty) =>
        a.name.localeCompare(b.name));
      const idx = enabled.findIndex((p: inputMethod.InputMethodProperty) => p.name === current.name);
      const target = enabled[(idx + 1) % enabled.length];
      hilog.info(DOMAIN, TAG, 'switchToNextInputMethod: %{public}s -> %{public}s', current.name, target.name);
      await inputMethod.switchInputMethod(target);
    } catch (e) {
      const err = e as BusinessError;
      hilog.error(DOMAIN, TAG, 'switchToNextInputMethod failed: %{public}d %{public}s', err.code, err.message);
    }
  }

  // Hand off to the system's preset keyboard (the Huawei one), whose cloud voice
  // input is far more accurate than the offline model Core Speech Kit allows us.
  // Its globe key switches back.
  async switchToSystemInputMethod(): Promise<void> {
    try {
      const target = inputMethod.getDefaultInputMethod();
      if (target.name === inputMethod.getCurrentInputMethod().name) {
        hilog.warn(DOMAIN, TAG, 'switchToSystemInputMethod: already the system input method');
        return;
      }
      hilog.info(DOMAIN, TAG, 'switchToSystemInputMethod -> %{public}s', target.name);
      await inputMethod.switchInputMethod(target);
    } catch (e) {
      const err = e as BusinessError;
      hilog.error(DOMAIN, TAG, 'switchToSystemInputMethod failed: %{public}d %{public}s', err.code, err.message);
    }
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
