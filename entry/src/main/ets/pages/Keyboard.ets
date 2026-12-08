import { DOCKED_LAYOUT, FLOAT_LAYOUT, keyboardService, PANEL_HEADER_H_VP, PANEL_PAD_TOP_VP, PanelLayout } from '../inputmethod/KeyboardService';
import { voiceService } from '../inputmethod/VoiceService';
import { QUICK_GROUPS, QuickButton, QuickGroup } from '../inputmethod/KeyData';

// Look and size follow the system (Huawei) keyboard on the MatePad, measured from
// screenshots at density 2.375: light panel, white character keys, grey function
// keys, 5vp key radius, a 1vp bottom shadow and a 5vp column gap. Key height and row gap
// come from the floating / docked PanelLayout (KeyboardService).
const BG_PANEL = '#E3E4E6';
const BG_KEY = '#FFFFFF';
const BG_FN = '#BCC1C7';
const BG_HEADER_BUTTON = '#D7D8DA';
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
const HEADER_H = PANEL_HEADER_H_VP;
const HEADER_BUTTON = 25;
// A vertical swipe on the keys scrolls the terminal: one wheel report (tmux
// scrolls 5 lines for each) per this many vp of finger travel.
const SCROLL_STEP_VP = 30;

@Entry
@Component
struct Keyboard {
  @State collapsed: boolean = false;
  @State floating: boolean = keyboardService.isFloating();

  private layout(): PanelLayout {
    return this.floating ? FLOAT_LAYOUT : DOCKED_LAYOUT;
  }
  @State activeGroupIdx: number = 0;
  @State voiceListening: boolean = false;
  @State voiceStatus: string = '';
  @State voicePreview: string = '';

  private dragStartDisplayX: number = 0;
  private dragStartDisplayY: number = 0;
  private dragStartWinX: number = 0;
  private dragStartWinY: number = 0;
  private dragging: boolean = false;
  private scrollSentSteps: number = 0;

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
    }
  }

  private handleVoiceTouch(event: TouchEvent): void {
    if (event.type === TouchType.Down) {
      voiceService.start();
    } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
      voiceService.stop();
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

  // Header, like the system keyboard's floating header: a round icon button with a
  // caption on the left (dock / float), the drag handle in the middle, and a round
  // icon button on the right (switch input method).
  @Builder
  HeaderButton(icon: Resource, onTap: () => void) {
    Button({ type: ButtonType.Circle, stateEffect: true }) {
      SymbolGlyph(icon)
        .fontSize(14)
        .fontColor([FG_PRIMARY])
    }
    .width(HEADER_BUTTON)
    .height(HEADER_BUTTON)
    .backgroundColor(BG_HEADER_BUTTON)
    .onClick(() => onTap())
  }

  @Builder
  DragHandleBar() {
    Row() {
      Row({ space: 8 }) {
        this.HeaderButton(
          this.floating ? $r('sys.symbol.arrow_down_right_and_arrow_up_left')
            : $r('sys.symbol.arrow_up_left_and_arrow_down_right'),
          () => { this.toggleFloating(); })
        Text(this.floating ? '停靠到底部' : '悬浮')
          .fontSize(12)
          .fontColor(FG_SECONDARY)
          .onClick(() => { this.toggleFloating(); })
      }
      .layoutWeight(1)

      Row() {
        Column()
          .width(48)
          .height(4)
          .borderRadius(2)
          .backgroundColor(HANDLE)
      }
      .layoutWeight(1)
      .height(HEADER_H)
      .justifyContent(FlexAlign.Center)
      .onTouch((e: TouchEvent) => { this.handleDragTouch(e); })

      // Right third left empty, so the handle stays centred.
      Row()
        .layoutWeight(1)
    }
    .width('100%')
    .height(HEADER_H)
    .alignItems(VerticalAlign.Center)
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
      // 7 uniform columns: ▲ | 按住说话(2 cols) | ^C | Esc | ⏎ | hide
      Row({ space: COL_GAP }) {
        this.IconKey($r('sys.symbol.chevron_up'), BG_FN, () => { this.toggleCollapsed(); })
        this.VoiceKey(2)
        this.TextKey('^C', BG_KEY, FG_DANGER, () => { keyboardService.insertText('\x03'); })
        this.TextKey('Esc', BG_KEY, FG_PRIMARY, () => { keyboardService.insertText('\x1b'); })
        this.IconKey($r('sys.symbol.return_down_left'), BG_FN, () => { keyboardService.sendEnter(); })
        this.IconKey($r('sys.symbol.chevron_down'), BG_FN, () => { keyboardService.hideKeyboard(); })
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

  @Builder
  ExpandedKeyboard() {
    Column({ space: this.layout().rowGap }) {
      this.DragHandleBar()

      // Row 0, like the system keyboard's toolbar: plain text tabs for the 5 quick
      // groups (the active one in the accent colour), then 收起 and the hide chevron.
      Row({ space: COL_GAP }) {
        ForEach(QUICK_GROUPS, (group: QuickGroup, idx: number) => {
          Text(group.label)
            .fontSize(16)
            .fontWeight(idx === this.activeGroupIdx ? FontWeight.Bold : FontWeight.Normal)
            .fontColor(idx === this.activeGroupIdx ? FG_ACCENT : FG_SECONDARY)
            .textAlign(TextAlign.Center)
            .height(this.layout().keyH)
            .layoutWeight(1)
            .onClick(() => { this.activeGroupIdx = idx; })
        }, (group: QuickGroup) => group.id)

        // 收起 folds the keyboard to one row. A grey pill, so it does not read as
        // one more group tab.
        Row() {
          Row({ space: 2 }) {
            SymbolGlyph($r('sys.symbol.chevron_down'))
              .fontSize(14)
              .fontColor([FG_PRIMARY])
            Text('收起')
              .fontSize(14)
              .fontColor(FG_PRIMARY)
          }
          .height(HEADER_BUTTON + 5)
          .padding({ left: 8, right: 10 })
          .borderRadius((HEADER_BUTTON + 5) / 2)
          .backgroundColor(BG_HEADER_BUTTON)
        }
        .height(this.layout().keyH)
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .onClick(() => { this.toggleCollapsed(); })
        Row() {
          SymbolGlyph($r('sys.symbol.chevron_down'))
            .fontSize(ICON_FP)
            .fontColor([FG_SECONDARY])
        }
        .height(this.layout().keyH)
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .onClick(() => { keyboardService.hideKeyboard(); })
      }
      .width('100%')

      // Row 1: 7 quick-group keys
      Row({ space: COL_GAP }) {
        ForEach(QUICK_GROUPS[this.activeGroupIdx].buttons, (btn: QuickButton) => {
          this.TextKey(btn.label, BG_KEY, FG_PRIMARY, () => {
            keyboardService.sendCommand(btn.payload, btn.sendEnter === true);
          })
        }, (btn: QuickButton) => `${this.activeGroupIdx}_${btn.label}`)
      }
      .width('100%')

      // Row 2: 7 terminal control keys
      Row({ space: COL_GAP }) {
        this.TextKey('^C', BG_KEY, FG_DANGER, () => { keyboardService.insertText('\x03'); })
        this.TextKey('Esc', BG_KEY, FG_PRIMARY, () => { keyboardService.insertText('\x1b'); })
        this.TextKey('Tab', BG_KEY, FG_PRIMARY, () => { keyboardService.insertText('\t'); })
        this.TextKey('S-Tab', BG_KEY, FG_PRIMARY, () => { keyboardService.insertText('\x1b[Z'); })
        this.TextKey('PgUp', BG_KEY, FG_PRIMARY, () => { keyboardService.insertText('\x1b[5~'); })
        this.TextKey('PgDn', BG_KEY, FG_PRIMARY, () => { keyboardService.insertText('\x1b[6~'); })
        this.TextKey('|', BG_KEY, FG_PRIMARY, () => { keyboardService.insertText('|'); })
      }
      .width('100%')

      // Row 3: 7 symbol & arrow keys
      Row({ space: COL_GAP }) {
        this.TextKey('~', BG_KEY, FG_PRIMARY, () => { keyboardService.insertText('~'); })
        this.TextKey('/', BG_KEY, FG_PRIMARY, () => { keyboardService.insertText('/'); })
        this.TextKey('-', BG_KEY, FG_PRIMARY, () => { keyboardService.insertText('-'); })
        this.TextKey('←', BG_KEY, FG_PRIMARY, () => { keyboardService.moveCursor(3); })
        this.TextKey('↑', BG_KEY, FG_PRIMARY, () => { keyboardService.moveCursor(1); })
        this.TextKey('↓', BG_KEY, FG_PRIMARY, () => { keyboardService.moveCursor(2); })
        this.TextKey('→', BG_KEY, FG_PRIMARY, () => { keyboardService.moveCursor(4); })
      }
      .width('100%')

      // Row 4: System voice (hand off to the system keyboard) + offline hold-to-talk
      // bar (3 cols) + Backspace + Enter, aligned to the 7-column grid
      Row({ space: COL_GAP }) {
        this.TextKey('系统语音', BG_FN, FG_PRIMARY, () => { keyboardService.switchToSystemInputMethod(); })
        // Next input method: where the system keyboard has its globe key.
        this.IconKey($r('sys.symbol.keyboard_badge_globe'), BG_FN, () => { keyboardService.switchToNextInputMethod(); })
        this.VoiceKey(3)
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
        .onActionUpdate((e: GestureEvent) => {
          if (!this.dragging && !this.voiceListening) {
            this.handleScrollPan(e.offsetY);
          }
        })
    )
  }
}
