import { keyboardService } from '../inputmethod/KeyboardService';
import { voiceService } from '../inputmethod/VoiceService';
import { QUICK_GROUPS, QuickButton, QuickGroup } from '../inputmethod/KeyData';

const BG_PANEL = '#161B22';
const BG_KEY = '#252A34';
const BG_MOD = '#303746';
const BG_QUICK = '#1E2633';
const BG_ACTIVE = '#1F6FEB';
const BG_VOICE_IDLE = '#1D4ED8';
const BG_VOICE_REC = '#DC2626';
const BG_ENTER = '#238636';
const BG_TAB_IDLE = '#1F242D';
const FG_PRIMARY = '#F0F6FC';
const FG_MUTED = '#9BA4B5';
const BORDER_FLOAT = '#3A4354';

const KEY_H = 44;
const KEY_GAP = 6;

@Entry
@Component
struct Keyboard {
  @State collapsed: boolean = false;
  @State floating: boolean = keyboardService.isFloating();
  @State activeGroupIdx: number = 0;
  @State voiceListening: boolean = false;
  @State voiceStatus: string = '';
  @State voicePreview: string = '';

  private dragStartDisplayX: number = 0;
  private dragStartDisplayY: number = 0;
  private dragStartWinX: number = 0;
  private dragStartWinY: number = 0;
  private dragging: boolean = false;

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

  @Builder
  DragHandleBar() {
    Row() {
      Row() {
        Column()
          .width(64)
          .height(5)
          .borderRadius(3)
          .backgroundColor('#8B949E')
      }
      .layoutWeight(1)
      .height(30)
      .justifyContent(FlexAlign.Center)
      .alignItems(VerticalAlign.Center)
      .onTouch((e: TouchEvent) => { this.handleDragTouch(e); })

      Button('🌐 切换', { type: ButtonType.Normal, stateEffect: true })
        .fontSize(12)
        .fontColor(FG_MUTED)
        .backgroundColor(BG_TAB_IDLE)
        .borderRadius(6)
        .height(24)
        .padding({ left: 10, right: 10 })
        .margin({ right: 6 })
        .onClick(() => { keyboardService.switchToNextInputMethod(); })

      Button(this.floating ? '停靠' : '悬浮', { type: ButtonType.Normal, stateEffect: true })
        .fontSize(12)
        .fontColor(FG_MUTED)
        .backgroundColor(BG_TAB_IDLE)
        .borderRadius(6)
        .height(24)
        .padding({ left: 10, right: 10 })
        .onClick(() => { this.toggleFloating(); })
    }
    .width('100%')
    .padding({ left: 4, right: 2 })
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  UniformKey(label: string, bg: string, fg: string, fontVp: number, onTap: () => void) {
    Button(label, { type: ButtonType.Normal, stateEffect: true })
      .fontSize(fontVp)
      .fontWeight(FontWeight.Medium)
      .fontColor(fg)
      .backgroundColor(bg)
      .borderRadius(8)
      .height(KEY_H)
      .padding({ left: 2, right: 2 })
      .layoutWeight(1)
      .onClick(() => onTap())
  }

  @Builder
  CollapsedBar() {
    Column({ space: 4 }) {
      if (this.floating) {
        this.DragHandleBar()
      }
      // 7 uniform columns: ▲ | 按住说话(2 cols) | ^C | Esc | ⏎ | ×
      Row({ space: KEY_GAP }) {
        this.UniformKey('▲', BG_ACTIVE, FG_PRIMARY, 15, () => { this.toggleCollapsed(); })

        Button(this.voiceListening ? '● 聆听中' : '按住说话', { type: ButtonType.Normal, stateEffect: true })
          .fontSize(14)
          .fontWeight(FontWeight.Bold)
          .fontColor(FG_PRIMARY)
          .backgroundColor(this.voiceListening ? BG_VOICE_REC : BG_VOICE_IDLE)
          .borderRadius(8)
          .height(KEY_H)
          .layoutWeight(2)
          .onTouch((e: TouchEvent) => { this.handleVoiceTouch(e); })

        this.UniformKey('^C', BG_MOD, '#F87171', 14, () => { keyboardService.insertText('\x03'); })
        this.UniformKey('Esc', BG_MOD, FG_PRIMARY, 14, () => { keyboardService.insertText('\x1b'); })
        this.UniformKey('⏎', BG_ENTER, FG_PRIMARY, 17, () => { keyboardService.sendEnter(); })
        this.UniformKey('×', BG_TAB_IDLE, FG_MUTED, 16, () => { keyboardService.hideKeyboard(); })
      }
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .padding({
      left: 8,
      right: 8,
      top: this.floating ? 4 : 6,
      bottom: this.floating ? 8 : 18
    })
    .justifyContent(FlexAlign.Center)
  }

  @Builder
  ExpandedKeyboard() {
    Column({ space: KEY_GAP }) {
      this.DragHandleBar()

      // Row 0: 7 identical keys (5 group tabs + Collapse + Hide)
      Row({ space: KEY_GAP }) {
        ForEach(QUICK_GROUPS, (group: QuickGroup, idx: number) => {
          Button(group.label, { type: ButtonType.Normal, stateEffect: true })
            .fontSize(13)
            .fontWeight(idx === this.activeGroupIdx ? FontWeight.Bold : FontWeight.Medium)
            .fontColor(idx === this.activeGroupIdx ? FG_PRIMARY : FG_MUTED)
            .backgroundColor(idx === this.activeGroupIdx ? BG_ACTIVE : BG_TAB_IDLE)
            .borderRadius(8)
            .height(KEY_H)
            .padding({ left: 2, right: 2 })
            .layoutWeight(1)
            .onClick(() => { this.activeGroupIdx = idx; })
        }, (group: QuickGroup) => group.id)

        this.UniformKey('收起', BG_MOD, FG_PRIMARY, 13, () => { this.toggleCollapsed(); })
        this.UniformKey('隐藏', BG_TAB_IDLE, FG_MUTED, 13, () => { keyboardService.hideKeyboard(); })
      }
      .width('100%')

      // Row 1: 7 identical quick-group keys
      Row({ space: KEY_GAP }) {
        ForEach(QUICK_GROUPS[this.activeGroupIdx].buttons, (btn: QuickButton) => {
          Button(btn.label, { type: ButtonType.Normal, stateEffect: true })
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor(FG_PRIMARY)
            .backgroundColor(BG_QUICK)
            .borderRadius(8)
            .height(KEY_H)
            .padding({ left: 2, right: 2 })
            .layoutWeight(1)
            .onClick(() => {
              keyboardService.sendCommand(btn.payload, btn.sendEnter === true);
            })
        }, (btn: QuickButton) => `${this.activeGroupIdx}_${btn.label}`)
      }
      .width('100%')

      // Row 2: 7 identical terminal control keys
      Row({ space: KEY_GAP }) {
        this.UniformKey('^C', BG_MOD, '#F87171', 14, () => { keyboardService.insertText('\x03'); })
        this.UniformKey('Esc', BG_MOD, FG_PRIMARY, 14, () => { keyboardService.insertText('\x1b'); })
        this.UniformKey('Tab', BG_MOD, FG_PRIMARY, 14, () => { keyboardService.insertText('\t'); })
        this.UniformKey('S-Tab', BG_MOD, FG_PRIMARY, 13, () => { keyboardService.insertText('\x1b[Z'); })
        this.UniformKey('PgUp', BG_MOD, FG_PRIMARY, 13, () => { keyboardService.insertText('\x1b[5~'); })
        this.UniformKey('PgDn', BG_MOD, FG_PRIMARY, 13, () => { keyboardService.insertText('\x1b[6~'); })
        this.UniformKey('|', BG_KEY, FG_PRIMARY, 16, () => { keyboardService.insertText('|'); })
      }
      .width('100%')

      // Row 3: 7 identical symbol & arrow keys
      Row({ space: KEY_GAP }) {
        this.UniformKey('~', BG_KEY, FG_PRIMARY, 16, () => { keyboardService.insertText('~'); })
        this.UniformKey('/', BG_KEY, FG_PRIMARY, 16, () => { keyboardService.insertText('/'); })
        this.UniformKey('-', BG_KEY, FG_PRIMARY, 16, () => { keyboardService.insertText('-'); })
        this.UniformKey('←', BG_MOD, FG_PRIMARY, 18, () => { keyboardService.moveCursor(3); })
        this.UniformKey('↑', BG_MOD, FG_PRIMARY, 18, () => { keyboardService.moveCursor(1); })
        this.UniformKey('↓', BG_MOD, FG_PRIMARY, 18, () => { keyboardService.moveCursor(2); })
        this.UniformKey('→', BG_MOD, FG_PRIMARY, 18, () => { keyboardService.moveCursor(4); })
      }
      .width('100%')

      // Row 4: Voice button (5 cols) + Backspace (1 col) + Enter (1 col), aligned to the 7-column grid
      Row({ space: KEY_GAP }) {
        Button(this.voiceButtonLabel(), { type: ButtonType.Normal, stateEffect: true })
          .fontSize(this.voicePreview.length > 0 ? 14 : 16)
          .fontWeight(FontWeight.Bold)
          .fontColor(FG_PRIMARY)
          .backgroundColor(this.voiceListening ? BG_VOICE_REC : BG_VOICE_IDLE)
          .borderRadius(8)
          .height(KEY_H)
          .padding({ left: 10, right: 10 })
          .layoutWeight(5)
          .onTouch((e: TouchEvent) => { this.handleVoiceTouch(e); })

        this.UniformKey('⌫', BG_MOD, FG_PRIMARY, 18, () => { keyboardService.deleteForward(); })
        this.UniformKey('⏎', BG_ENTER, FG_PRIMARY, 18, () => { keyboardService.sendEnter(); })
      }
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .padding({
      left: 8,
      right: 8,
      top: 4,
      bottom: this.floating ? 8 : 20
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
    .border(this.floating ? { width: 1, color: BORDER_FLOAT } : { width: 0 })
    .clip(true)
  }
}
