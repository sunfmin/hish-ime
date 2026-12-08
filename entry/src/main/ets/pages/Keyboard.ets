import { keyboardService } from '../inputmethod/KeyboardService';
import { voiceService } from '../inputmethod/VoiceService';
import { QUICK_GROUPS, QuickButton, QuickGroup } from '../inputmethod/KeyData';

const BG_PANEL = '#111318';
const BG_KEY = '#252A34';
const BG_MOD = '#303746';
const BG_QUICK = '#1E2633';
const BG_ACTIVE = '#1F6FEB';
const BG_VOICE_IDLE = '#1D4ED8';
const BG_VOICE_REC = '#DC2626';
const BG_ENTER = '#238636';
const BG_TAB_IDLE = '#1B2028';
const FG_PRIMARY = '#F0F6FC';
const FG_MUTED = '#9BA4B5';

@Entry
@Component
struct Keyboard {
  @State collapsed: boolean = false;
  @State activeGroupIdx: number = 0;
  @State voiceListening: boolean = false;
  @State voiceStatus: string = '';
  @State voicePreview: string = '';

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
  KeyCap(label: string, bg: string, fg: string, weight: number, heightVp: number, fontVp: number, onTap: () => void) {
    Button(label, { type: ButtonType.Normal, stateEffect: true })
      .fontSize(fontVp)
      .fontWeight(FontWeight.Medium)
      .fontColor(fg)
      .backgroundColor(bg)
      .borderRadius(8)
      .height(heightVp)
      .padding({ left: 2, right: 2 })
      .layoutWeight(weight)
      .onClick(() => onTap())
  }

  @Builder
  CollapsedBar() {
    Row({ space: 6 }) {
      this.KeyCap('▲ 展开', BG_ACTIVE, FG_PRIMARY, 1.4, 44, 14, () => { this.toggleCollapsed(); })

      Button(this.voiceListening ? '● 聆听中…' : '按住说话', { type: ButtonType.Normal, stateEffect: true })
        .fontSize(14)
        .fontWeight(FontWeight.Bold)
        .fontColor(FG_PRIMARY)
        .backgroundColor(this.voiceListening ? BG_VOICE_REC : BG_VOICE_IDLE)
        .borderRadius(8)
        .height(44)
        .layoutWeight(2.4)
        .onTouch((e: TouchEvent) => { this.handleVoiceTouch(e); })

      this.KeyCap('^C', BG_MOD, FG_PRIMARY, 0.9, 44, 14, () => { keyboardService.insertText('\x03'); })
      this.KeyCap('Esc', BG_MOD, FG_PRIMARY, 0.95, 44, 14, () => { keyboardService.insertText('\x1b'); })
      this.KeyCap('Tab', BG_MOD, FG_PRIMARY, 0.95, 44, 14, () => { keyboardService.insertText('\t'); })
      this.KeyCap('↑', BG_MOD, FG_PRIMARY, 0.85, 44, 16, () => { keyboardService.moveCursor(1); })
      this.KeyCap('↓', BG_MOD, FG_PRIMARY, 0.85, 44, 16, () => { keyboardService.moveCursor(2); })
      this.KeyCap('←', BG_MOD, FG_PRIMARY, 0.85, 44, 16, () => { keyboardService.moveCursor(3); })
      this.KeyCap('→', BG_MOD, FG_PRIMARY, 0.85, 44, 16, () => { keyboardService.moveCursor(4); })
      this.KeyCap('⏎', BG_ENTER, FG_PRIMARY, 1.1, 44, 17, () => { keyboardService.sendEnter(); })
      this.KeyCap('隐藏', BG_TAB_IDLE, FG_MUTED, 1.0, 44, 13, () => { keyboardService.hideKeyboard(); })
    }
    .width('100%')
    .height('100%')
    .padding({ left: 8, right: 8, top: 6, bottom: 18 })
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  ExpandedKeyboard() {
    Column({ space: 8 }) {
      // Row 0: Quick group tabs + Collapse / Hide
      Row({ space: 6 }) {
        ForEach(QUICK_GROUPS, (group: QuickGroup, idx: number) => {
          Button(group.label, { type: ButtonType.Normal, stateEffect: true })
            .fontSize(14)
            .fontWeight(idx === this.activeGroupIdx ? FontWeight.Bold : FontWeight.Medium)
            .fontColor(idx === this.activeGroupIdx ? FG_PRIMARY : FG_MUTED)
            .backgroundColor(idx === this.activeGroupIdx ? BG_ACTIVE : BG_TAB_IDLE)
            .borderRadius(7)
            .height(38)
            .padding({ left: 8, right: 8 })
            .layoutWeight(1)
            .onClick(() => { this.activeGroupIdx = idx; })
        }, (group: QuickGroup) => group.id)

        Button('▼ 收起', { type: ButtonType.Normal, stateEffect: true })
          .fontSize(13)
          .fontColor(FG_PRIMARY)
          .backgroundColor(BG_MOD)
          .borderRadius(7)
          .height(38)
          .padding({ left: 10, right: 10 })
          .onClick(() => { this.toggleCollapsed(); })

        Button('隐藏', { type: ButtonType.Normal, stateEffect: true })
          .fontSize(13)
          .fontColor(FG_MUTED)
          .backgroundColor(BG_TAB_IDLE)
          .borderRadius(7)
          .height(38)
          .padding({ left: 10, right: 10 })
          .onClick(() => { keyboardService.hideKeyboard(); })
      }
      .width('100%')

      // Row 1: Active quick group buttons
      Row({ space: 6 }) {
        ForEach(QUICK_GROUPS[this.activeGroupIdx].buttons, (btn: QuickButton) => {
          Button(btn.label, { type: ButtonType.Normal, stateEffect: true })
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor(FG_PRIMARY)
            .backgroundColor(BG_QUICK)
            .borderRadius(8)
            .height(44)
            .padding({ left: 4, right: 4 })
            .layoutWeight(1)
            .onClick(() => {
              keyboardService.sendCommand(btn.payload, btn.sendEnter === true);
            })
        }, (btn: QuickButton) => `${this.activeGroupIdx}_${btn.label}`)
      }
      .width('100%')

      // Row 2: Permanent terminal modifier & symbol row
      Row({ space: 6 }) {
        this.KeyCap('^C', BG_MOD, '#F87171', 1.0, 44, 15, () => { keyboardService.insertText('\x03'); })
        this.KeyCap('Esc', BG_MOD, FG_PRIMARY, 1.0, 44, 14, () => { keyboardService.insertText('\x1b'); })
        this.KeyCap('Tab', BG_MOD, FG_PRIMARY, 1.0, 44, 14, () => { keyboardService.insertText('\t'); })
        this.KeyCap('S-Tab', BG_MOD, FG_PRIMARY, 1.2, 44, 13, () => { keyboardService.insertText('\x1b[Z'); })
        this.KeyCap('|', BG_KEY, FG_PRIMARY, 0.9, 44, 17, () => { keyboardService.insertText('|'); })
        this.KeyCap('~', BG_KEY, FG_PRIMARY, 0.9, 44, 17, () => { keyboardService.insertText('~'); })
        this.KeyCap('/', BG_KEY, FG_PRIMARY, 0.9, 44, 17, () => { keyboardService.insertText('/'); })
        this.KeyCap('-', BG_KEY, FG_PRIMARY, 0.9, 44, 17, () => { keyboardService.insertText('-'); })
        this.KeyCap('PgUp', BG_MOD, FG_PRIMARY, 1.15, 44, 13, () => { keyboardService.insertText('\x1b[5~'); })
        this.KeyCap('PgDn', BG_MOD, FG_PRIMARY, 1.15, 44, 13, () => { keyboardService.insertText('\x1b[6~'); })
      }
      .width('100%')

      // Row 3: Arrows + BIG Hold-to-Speak Button + Backspace + Enter
      Row({ space: 8 }) {
        this.KeyCap('←', BG_MOD, FG_PRIMARY, 1.0, 68, 20, () => { keyboardService.moveCursor(3); })
        this.KeyCap('↑', BG_MOD, FG_PRIMARY, 1.0, 68, 20, () => { keyboardService.moveCursor(1); })
        this.KeyCap('↓', BG_MOD, FG_PRIMARY, 1.0, 68, 20, () => { keyboardService.moveCursor(2); })
        this.KeyCap('→', BG_MOD, FG_PRIMARY, 1.0, 68, 20, () => { keyboardService.moveCursor(4); })

        Button(this.voiceButtonLabel(), { type: ButtonType.Normal, stateEffect: true })
          .fontSize(this.voicePreview.length > 0 ? 15 : 18)
          .fontWeight(FontWeight.Bold)
          .fontColor(FG_PRIMARY)
          .backgroundColor(this.voiceListening ? BG_VOICE_REC : BG_VOICE_IDLE)
          .borderRadius(12)
          .height(68)
          .padding({ left: 12, right: 12 })
          .layoutWeight(4.6)
          .onTouch((e: TouchEvent) => { this.handleVoiceTouch(e); })

        this.KeyCap('⌫', BG_MOD, FG_PRIMARY, 1.2, 68, 21, () => { keyboardService.deleteForward(); })
        this.KeyCap('⏎', BG_ENTER, FG_PRIMARY, 1.4, 68, 22, () => { keyboardService.sendEnter(); })
      }
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .padding({ left: 10, right: 10, top: 10, bottom: 20 })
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
  }
}
