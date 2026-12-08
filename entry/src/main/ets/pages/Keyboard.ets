import { DOCKED_LAYOUT, FLOAT_LAYOUT, keyboardService, PANEL_PAD_TOP_VP, PanelLayout } from '../inputmethod/KeyboardService';
import { voiceService } from '../inputmethod/VoiceService';
import { QUICK_GROUPS, QuickButton, QuickGroup } from '../inputmethod/KeyData';
import { vibrator } from '@kit.SensorServiceKit';
import { BusinessError } from '@kit.BasicServicesKit';

// Look and size follow the system (Huawei) keyboard on the MatePad, measured from
// screenshots at density 2.375: light panel, white character keys, grey function
// keys, 5vp key radius, a 1vp bottom shadow and a 5vp column gap. Key height and row gap
// come from the floating / docked PanelLayout (KeyboardService).
const BG_PANEL = '#E3E4E6';
const BG_KEY = '#FFFFFF';
const BG_FN = '#BCC1C7';
const BG_VOICE_REC = '#E84026';
const KEY_SHADOW = '#92929A';
const HANDLE = '#B2B3B5';
const FG_PRIMARY = '#000000';
const FG_SECONDARY = '#424345';
const FG_ACCENT = '#0A59F7';
const FG_DANGER = '#E84026';
const FG_ON_COLOR = '#FFFFFF';

const KEY_RADIUS = 5;
const COL_GAP = 5;
const LABEL_FP = 18;
const ICON_FP = 22;
// A vertical swipe on the keys scrolls the terminal: one wheel report (tmux
// scrolls 5 lines for each) per this many vp of finger travel.
const SCROLL_STEP_VP = 30;
// tmux scrolls this many lines per wheel report (copy mode's WheelUpPane).
const LINES_PER_STEP = 5;
// One tick per scroll step, like a wheel's detents: the system's preset for
// scroll wheels and pickers, or a short pulse where it is missing.
const TICK_EFFECT = 'haptic.clock.timer';
const BG_SCROLL_VEIL = '#CCE3E4E6';
const TICK_INTENSITY = 40; // of 100
const VOICE_HOLD_MS = 250;
const VOICE_MOVE_SLOP_VP = 10; // as the scroll pan's start distance

@Entry
@Component
struct Keyboard {
  @State collapsed: boolean = false;
  @State floating: boolean = keyboardService.isFloating();

  private layout(): PanelLayout {
    return this.floating ? FLOAT_LAYOUT : DOCKED_LAYOUT;
  }
  @State activeGroupIdx: number = 0;
  // ABC tab: the key rows become a QWERTY layout; any group tab switches back.
  @State lettersMode: boolean = false;
  // ⇧: the next letter is upper case.
  @State shifted: boolean = false;
  @State voiceListening: boolean = false;
  @State voiceStatus: string = '';
  @State voicePreview: string = '';

  private dragStartDisplayX: number = 0;
  private dragStartDisplayY: number = 0;
  private dragStartWinX: number = 0;
  private dragStartWinY: number = 0;
  private dragging: boolean = false;
  private scrollSentSteps: number = 0;
  // Steps of the swipe in progress (> 0 up): drives the veil over the keys.
  @State scrollSteps: number = 0;
  @State scrolling: boolean = false;
  private tickSupported: boolean = vibrator.isSupportEffectSync(TICK_EFFECT);

  aboutToAppear(): void {
    voiceService.setCallbacks({
      onStateChange: (listening: boolean, status: string) => {
        this.voiceListening = listening;
        this.voiceStatus = status;
      },
      onPartialText: (text: string) => {
        this.voicePreview = text;
      },
      onFinalText: (text: string) => {
        this.voicePreview = '';
        keyboardService.insertText(text);
      }
    });
  }

  aboutToDisappear(): void {
    voiceService.setCallbacks(undefined);
  }

  private toggleCollapsed(): void {
    this.collapsed = !this.collapsed;
    keyboardService.setCollapsed(this.collapsed);
  }

  private toggleFloating(): void {
    this.floating = !this.floating;
    keyboardService.setFloating(this.floating);
  }

  private handleDragTouch(event: TouchEvent): void {
    if (!this.floating || event.touches.length === 0) {
      return;
    }
    const t = event.touches[0];
    if (event.type === TouchType.Down) {
      this.dragging = true;
      this.dragStartDisplayX = t.displayX;
      this.dragStartDisplayY = t.displayY;
      const pos = keyboardService.getFloatPosPx();
      this.dragStartWinX = pos[0];
      this.dragStartWinY = pos[1];
    } else if (event.type === TouchType.Move && this.dragging) {
      const density = keyboardService.getDensity();
      const dxPx = Math.round((t.displayX - this.dragStartDisplayX) * density);
      const dyPx = Math.round((t.displayY - this.dragStartDisplayY) * density);
      keyboardService.moveFloatingTo(this.dragStartWinX + dxPx, this.dragStartWinY + dyPx);
    } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
      this.dragging = false;
    }
  }

  // Finger down shows older output (wheel up), finger up newer (wheel down),
  // like scrolling a page.
  private handleScrollPan(offsetYVp: number): void {
    const steps = Math.trunc(offsetYVp / SCROLL_STEP_VP);
    const delta = steps - this.scrollSentSteps;
    if (delta !== 0) {
      keyboardService.scrollWheel(delta > 0, Math.abs(delta));
      this.scrollSentSteps = steps;
      this.scrolling = true;
      this.scrollSteps = steps;
      this.tick();
    }
  }

  private endScrollPan(): void {
    this.scrolling = false;
    this.scrollSteps = 0;
  }

  private tick(): void {
    const effect: vibrator.VibrateEffect = this.tickSupported
      ? { type: 'preset', effectId: TICK_EFFECT, count: 1, intensity: TICK_INTENSITY }
      : { type: 'time', duration: 6 };
    vibrator.startVibration(effect, { usage: 'touch' }).catch((err: BusinessError) => {
      console.error(`tick failed: ${err.code} ${err.message}`);
    });
  }

  // Over the keys while a swipe scrolls: which way and how far, so the swipe
  // reads as scrolling and not as pressing the key under the finger.
  @Builder
  ScrollVeil() {
    Column({ space: 6 }) {
      SymbolGlyph(this.scrollSteps > 0 ? $r('sys.symbol.chevron_up') : $r('sys.symbol.chevron_down'))
        .fontSize(32)
        .fontColor([FG_ACCENT])
      Text(`${this.scrollSteps > 0 ? '向上翻' : '向下翻'} ${Math.abs(this.scrollSteps) * LINES_PER_STEP} 行`)
        .fontSize(18)
        .fontColor(FG_PRIMARY)
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .backgroundColor(BG_SCROLL_VEIL)
    .hitTestBehavior(HitTestMode.None)
    .transition(TransitionEffect.OPACITY.animation({ duration: 120 }))
  }

  // The voice bar fills most of the bottom row, where upward swipes start, so
  // a press becomes voice only once the finger has stayed put for
  // VOICE_HOLD_MS; moving first makes it a swipe, which scrolls.
  private voiceHoldTimer: number | undefined = undefined;
  private voiceDownY: number = 0;
  private voiceStarted: boolean = false;

  private handleVoiceTouch(event: TouchEvent): void {
    const y = event.touches.length > 0 ? event.touches[0].y : this.voiceDownY;
    if (event.type === TouchType.Down) {
      this.voiceDownY = y;
      this.voiceStarted = false;
      this.cancelVoiceHold();
      this.voiceHoldTimer = setTimeout(() => {
        this.voiceHoldTimer = undefined;
        this.voiceStarted = true;
        voiceService.start();
      }, VOICE_HOLD_MS);
    } else if (event.type === TouchType.Move) {
      if (this.voiceHoldTimer !== undefined && Math.abs(y - this.voiceDownY) > VOICE_MOVE_SLOP_VP) {
        this.cancelVoiceHold();
      }
    } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
      this.cancelVoiceHold();
      if (this.voiceStarted) {
        this.voiceStarted = false;
        voiceService.stop();
      }
    }
  }

  private cancelVoiceHold(): void {
    if (this.voiceHoldTimer !== undefined) {
      clearTimeout(this.voiceHoldTimer);
      this.voiceHoldTimer = undefined;
    }
  }

  private voiceButtonLabel(): string {
    if (this.voicePreview.length > 0) {
      return this.voicePreview;
    }
    if (this.voiceListening) {
      return this.voiceStatus.length > 0 ? this.voiceStatus : '正在聆听… 松开发送';
    }
    if (this.voiceStatus.length > 0) {
      return this.voiceStatus;
    }
    return '按住说话';
  }

  // Floating only: a thin strip with the handle that moves the window.
  @Builder
  DragHandleBar() {
    Row() {
      Column()
        .width(48)
        .height(4)
        .borderRadius(2)
        .backgroundColor(HANDLE)
    }
    .width('100%')
    .height(FLOAT_LAYOUT.headerH)
    .justifyContent(FlexAlign.Center)
    .onTouch((e: TouchEvent) => { this.handleDragTouch(e); })
  }


  // One grid cell. Character keys are white, function keys grey, both with the
  // system keyboard's 1vp bottom shadow. Long labels shrink to fit.
  @Builder
  TextKey(label: string, bg: string, fg: string, onTap: () => void) {
    Button({ type: ButtonType.Normal, stateEffect: true }) {
      Text(label)
        .fontColor(fg)
        .maxFontSize(LABEL_FP)
        .minFontSize(11)
        .maxLines(1)
        .textAlign(TextAlign.Center)
    }
    .backgroundColor(bg)
    .borderRadius(KEY_RADIUS)
    .shadow({ radius: 0, color: KEY_SHADOW, offsetX: 0, offsetY: 1 })
    .height(this.layout().keyH)
    .padding({ left: 2, right: 2 })
    .layoutWeight(1)
    .onClick(() => onTap())
  }

  @Builder
  IconKey(icon: Resource, bg: string, onTap: () => void) {
    Button({ type: ButtonType.Normal, stateEffect: true }) {
      SymbolGlyph(icon)
        .fontSize(ICON_FP)
        .fontColor([FG_PRIMARY])
    }
    .backgroundColor(bg)
    .borderRadius(KEY_RADIUS)
    .shadow({ radius: 0, color: KEY_SHADOW, offsetX: 0, offsetY: 1 })
    .height(this.layout().keyH)
    .layoutWeight(1)
    .onClick(() => onTap())
  }

  // Hold-to-talk bar, styled like the system keyboard's space bar.
  @Builder
  VoiceKey(weight: number) {
    Button({ type: ButtonType.Normal, stateEffect: true }) {
      Row({ space: 6 }) {
        SymbolGlyph($r('sys.symbol.mic'))
          .fontSize(18)
          .fontColor([this.voiceListening ? FG_ON_COLOR : FG_PRIMARY])
        Text(this.voiceButtonLabel())
          .fontColor(this.voiceListening ? FG_ON_COLOR : FG_PRIMARY)
          .maxFontSize(16)
          .minFontSize(11)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .justifyContent(FlexAlign.Center)
      .padding({ left: 10, right: 10 })
    }
    .backgroundColor(this.voiceListening ? BG_VOICE_REC : BG_KEY)
    .borderRadius(KEY_RADIUS)
    .shadow({ radius: 0, color: KEY_SHADOW, offsetX: 0, offsetY: 1 })
    .height(this.layout().keyH)
    .layoutWeight(weight)
    .onTouch((e: TouchEvent) => { this.handleVoiceTouch(e); })
  }

  @Builder
  CollapsedBar() {
    Column({ space: 8 }) {
      if (this.floating) {
        this.DragHandleBar()
      }
      // 7 uniform columns: ▲ | ^C | Esc | 按住说话(2 cols) | ⌫ | ⏎ (the right end
      // matches the expanded keyboard's bottom row)
      Row({ space: COL_GAP }) {
        this.IconKey($r('sys.symbol.chevron_up'), BG_FN, () => { this.toggleCollapsed(); })
        this.TextKey('^C', BG_KEY, FG_DANGER, () => { keyboardService.insertText('\x03'); })
        this.TextKey('Esc', BG_KEY, FG_PRIMARY, () => { keyboardService.insertText('\x1b'); })
        this.VoiceKey(2)
        this.IconKey($r('sys.symbol.delete_left'), BG_FN, () => { keyboardService.deleteForward(); })
        this.IconKey($r('sys.symbol.return_down_left'), BG_FN, () => { keyboardService.sendEnter(); })
      }
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .padding({
      left: 12,
      right: 12,
      top: this.floating ? 4 : 6,
      bottom: this.floating ? 10 : 18
    })
    .justifyContent(FlexAlign.Center)
  }

  private groupActive(idx: number): boolean {
    return !this.lettersMode && idx === this.activeGroupIdx;
  }

  private typeLetter(ch: string): void {
    keyboardService.insertText(this.shifted ? ch.toUpperCase() : ch);
    this.shifted = false;
  }

  @Builder
  LetterKey(ch: string) {
    this.TextKey(this.shifted ? ch.toUpperCase() : ch, BG_KEY, FG_PRIMARY, () => { this.typeLetter(ch); })
  }

  // QWERTY on the same four rows as the command keys, on a 10-column grid.
  @Builder
  LetterRows() {
    Row({ space: COL_GAP }) {
      ForEach(['q', 'w', 'e', 'r', 't', 'y', 'u', 'i', 'o', 'p'], (ch: string) => {
        this.LetterKey(ch)
      }, (ch: string) => ch)
    }
    .width('100%')

    Row({ space: COL_GAP }) {
      Blank().layoutWeight(0.5)
      ForEach(['a', 's', 'd', 'f', 'g', 'h', 'j', 'k', 'l'], (ch: string) => {
        this.LetterKey(ch)
      }, (ch: string) => ch)
      Blank().layoutWeight(0.5)
    }
    .width('100%')

    Row({ space: COL_GAP }) {
      Button({ type: ButtonType.Normal, stateEffect: true }) {
        Text('⇧')
          .fontSize(LABEL_FP)
          .fontColor(this.shifted ? FG_ON_COLOR : FG_PRIMARY)
      }
      .backgroundColor(this.shifted ? FG_ACCENT : BG_FN)
      .borderRadius(KEY_RADIUS)
      .shadow({ radius: 0, color: KEY_SHADOW, offsetX: 0, offsetY: 1 })
      .height(this.layout().keyH)
      .layoutWeight(1.5)
      .onClick(() => { this.shifted = !this.shifted; })
      ForEach(['z', 'x', 'c', 'v', 'b', 'n', 'm'], (ch: string) => {
        this.LetterKey(ch)
      }, (ch: string) => ch)
      Row() {
        this.IconKey($r('sys.symbol.delete_left'), BG_FN, () => { keyboardService.deleteForward(); })
      }
      .layoutWeight(1.5)
    }
    .width('100%')

    Row({ space: COL_GAP }) {
      Row() {
        this.IconKey($r('sys.symbol.worldclock'), BG_FN, () => { keyboardService.switchToNextInputMethod(); })
      }
      .layoutWeight(1.5)
      this.VoiceKey(2.5)
      Row() {
        this.TextKey('空格', BG_KEY, FG_SECONDARY, () => { keyboardService.insertText(' '); })
      }
      .layoutWeight(4)
      Row() {
        this.IconKey($r('sys.symbol.return_down_left'), BG_FN, () => { keyboardService.sendEnter(); })
      }
      .layoutWeight(2)
    }
    .width('100%')
  }

  @Builder
  ExpandedKeyboard() {
    Column({ space: this.layout().rowGap }) {
      if (this.floating) {
        this.DragHandleBar()
      }

      // Row 0, like the system keyboard's toolbar: plain text tabs for the 5 quick
      // groups (the active one in the accent colour), then 收起 and the
      // float / dock toggle.
      Row({ space: COL_GAP }) {
        ForEach(QUICK_GROUPS, (group: QuickGroup, idx: number) => {
          Text(group.label)
            .fontSize(16)
            .fontWeight(this.groupActive(idx) ? FontWeight.Bold : FontWeight.Normal)
            .fontColor(this.groupActive(idx) ? FG_ACCENT : FG_SECONDARY)
            .textAlign(TextAlign.Center)
            .height(this.layout().keyH)
            .layoutWeight(1)
            .onClick(() => {
              this.activeGroupIdx = idx;
              this.lettersMode = false;
            })
        }, (group: QuickGroup) => group.id)

        Text('ABC')
          .fontSize(16)
          .fontWeight(this.lettersMode ? FontWeight.Bold : FontWeight.Normal)
          .fontColor(this.lettersMode ? FG_ACCENT : FG_SECONDARY)
          .textAlign(TextAlign.Center)
          .height(this.layout().keyH)
          .layoutWeight(1)
          .onClick(() => { this.lettersMode = true; })

        // Fold to one row: an icon, styled like the float / dock toggle beside it.
        Row() {
          SymbolGlyph($r('sys.symbol.chevron_down'))
            .fontSize(ICON_FP - 2)
            .fontColor([FG_SECONDARY])
        }
        .height(this.layout().keyH)
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .onClick(() => { this.toggleCollapsed(); })
        Row() {
          SymbolGlyph(this.floating ? $r('sys.symbol.arrow_down_right_and_arrow_up_left')
            : $r('sys.symbol.arrow_up_left_and_arrow_down_right'))
            .fontSize(ICON_FP - 2)
            .fontColor([FG_SECONDARY])
        }
        .height(this.layout().keyH)
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .onClick(() => { this.toggleFloating(); })
      }
      .width('100%')

      if (this.lettersMode) {
        this.LetterRows()
      } else {
        // Row 1: 7 quick-group keys
        Row({ space: COL_GAP }) {
          ForEach(QUICK_GROUPS[this.activeGroupIdx].buttons, (btn: QuickButton) => {
            this.TextKey(btn.label, BG_KEY, FG_PRIMARY, () => {
              keyboardService.sendCommand(btn.payload, btn.sendEnter === true);
            })
          }, (btn: QuickButton) => `${this.activeGroupIdx}_${btn.label}`)
        }
        .width('100%')

        // Rows 2-3, placed as on a desktop keyboard: Esc above Tab on the left,
        // the arrows as an inverted T on the right with PgUp / PgDn beside ↑,
        // symbols in between.
        Row({ space: COL_GAP }) {
          this.TextKey('Esc', BG_KEY, FG_PRIMARY, () => { keyboardService.insertText('\x1b'); })
          this.TextKey('~', BG_KEY, FG_PRIMARY, () => { keyboardService.insertText('~'); })
          this.TextKey('-', BG_KEY, FG_PRIMARY, () => { keyboardService.insertText('-'); })
          this.TextKey('|', BG_KEY, FG_PRIMARY, () => { keyboardService.insertText('|'); })
          this.TextKey('PgUp', BG_KEY, FG_PRIMARY, () => { keyboardService.insertText('\x1b[5~'); })
          this.TextKey('↑', BG_KEY, FG_PRIMARY, () => { keyboardService.moveCursor(1); })
          this.TextKey('PgDn', BG_KEY, FG_PRIMARY, () => { keyboardService.insertText('\x1b[6~'); })
        }
        .width('100%')

        Row({ space: COL_GAP }) {
          this.TextKey('Tab', BG_KEY, FG_PRIMARY, () => { keyboardService.insertText('\t'); })
          this.TextKey('S-Tab', BG_KEY, FG_PRIMARY, () => { keyboardService.insertText('\x1b[Z'); })
          this.TextKey('^C', BG_KEY, FG_DANGER, () => { keyboardService.insertText('\x03'); })
          this.TextKey('/', BG_KEY, FG_PRIMARY, () => { keyboardService.insertText('/'); })
          this.TextKey('←', BG_KEY, FG_PRIMARY, () => { keyboardService.moveCursor(3); })
          this.TextKey('↓', BG_KEY, FG_PRIMARY, () => { keyboardService.moveCursor(2); })
          this.TextKey('→', BG_KEY, FG_PRIMARY, () => { keyboardService.moveCursor(4); })
        }
        .width('100%')

        // Row 4: globe (next input method) + hold-to-talk bar (4 cols) + Backspace
        // + Enter, on the 7-column grid
        Row({ space: COL_GAP }) {
          // Next input method: the system keyboard's globe key, same place, same icon.
          this.IconKey($r('sys.symbol.worldclock'), BG_FN, () => { keyboardService.switchToNextInputMethod(); })
          this.VoiceKey(4)
          this.IconKey($r('sys.symbol.delete_left'), BG_FN, () => { keyboardService.deleteForward(); })
          this.IconKey($r('sys.symbol.return_down_left'), BG_FN, () => { keyboardService.sendEnter(); })
        }
        .width('100%')
      }
    }
    .width('100%')
    .height('100%')
    .padding({
      left: 12,
      right: 12,
      top: PANEL_PAD_TOP_VP,
      bottom: this.layout().padBottom
    })
  }

  build() {
    Stack() {
      if (this.collapsed) {
        this.CollapsedBar()
      } else {
        this.ExpandedKeyboard()
      }
      if (this.scrolling) {
        this.ScrollVeil()
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(BG_PANEL)
    .borderRadius(this.floating ? 16 : 0)
    .clip(true)
    // Vertical swipes anywhere on the panel scroll the terminal. Taps still reach
    // the keys: the pan starts only after the finger has moved 10vp. The header's
    // drag handle keeps moving the floating window.
    .parallelGesture(
      PanGesture({ direction: PanDirection.Vertical, distance: 10 })
        .onActionStart(() => { this.scrollSentSteps = 0; })
        .onActionEnd(() => { this.endScrollPan(); })
        .onActionCancel(() => { this.endScrollPan(); })
        .onActionUpdate((e: GestureEvent) => {
          if (!this.dragging && !this.voiceListening) {
            this.handleScrollPan(e.offsetY);
          }
        })
    )
  }
}
