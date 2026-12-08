import { speechRecognizer } from '@kit.CoreSpeechKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { BusinessError } from '@kit.BasicServicesKit';

const DOMAIN = 0x0001;
const TAG = 'HishIMEVoice';

export interface VoiceCallbacks {
  onStateChange: (listening: boolean, status: string) => void;
  onPartialText: (text: string) => void;
  onFinalText: (text: string) => void;
}

export class VoiceService {
  private engine: speechRecognizer.SpeechRecognitionEngine | undefined = undefined;
  private sessionId: string = '';
  private sessionCounter: number = 0;
  private latestText: string = '';
  private emittedFinal: boolean = false;
  private listening: boolean = false;
  private callbacks: VoiceCallbacks | undefined = undefined;

  setCallbacks(cb: VoiceCallbacks | undefined): void {
    this.callbacks = cb;
  }

  private async ensureEngine(): Promise<speechRecognizer.SpeechRecognitionEngine> {
    if (this.engine) {
      return this.engine;
    }
    const initParams: speechRecognizer.CreateEngineParams = {
      language: 'zh-CN',
      online: 1,
      extraParams: {
        'locate': 'CN',
        'recognizerMode': 'short'
      }
    };
    const eng = await speechRecognizer.createEngine(initParams);
    eng.setListener({
      onStart: (sid: string, msg: string) => {
        hilog.info(DOMAIN, TAG, 'onStart sid=%{public}s msg=%{public}s', sid, msg);
        if (this.callbacks) {
          this.callbacks.onStateChange(true, '正在聆听… 松开发送');
        }
      },
      onEvent: (sid: string, eventCode: number, msg: string) => {
        hilog.info(DOMAIN, TAG, 'onEvent sid=%{public}s code=%{public}d msg=%{public}s', sid, eventCode, msg);
      },
      onResult: (sid: string, result: speechRecognizer.SpeechRecognitionResult) => {
        hilog.info(DOMAIN, TAG, 'onResult sid=%{public}s isFinal=%{public}s isLast=%{public}s text=%{public}s',
          sid, String(result.isFinal), String(result.isLast), result.result);
        if (result.result && result.result.length > 0) {
          this.latestText = result.result;
          if (this.callbacks) {
            this.callbacks.onPartialText(this.latestText);
          }
        }
        if ((result.isFinal || result.isLast) && !this.emittedFinal && !this.listening) {
          this.flushFinal();
        }
      },
      onComplete: (sid: string, msg: string) => {
        hilog.info(DOMAIN, TAG, 'onComplete sid=%{public}s msg=%{public}s', sid, msg);
        this.listening = false;
        this.flushFinal();
        if (this.callbacks) {
          this.callbacks.onStateChange(false, '');
        }
      },
      onError: (sid: string, errorCode: number, errorMessage: string) => {
        hilog.error(DOMAIN, TAG, 'onError sid=%{public}s code=%{public}d msg=%{public}s', sid, errorCode, errorMessage);
        this.listening = false;
        if (this.latestText.length > 0 && !this.emittedFinal) {
          this.flushFinal();
        }
        if (this.callbacks) {
          this.callbacks.onStateChange(false, `语音错误(${errorCode}): ${errorMessage}`);
        }
      }
    });
    this.engine = eng;
    return eng;
  }

  private flushFinal(): void {
    if (this.emittedFinal) {
      return;
    }
    this.emittedFinal = true;
    const text = this.latestText.trim();
    this.latestText = '';
    if (text.length > 0 && this.callbacks) {
      this.callbacks.onFinalText(text);
    }
  }

  async start(): Promise<void> {
    if (this.listening) {
      return;
    }
    this.listening = true;
    this.latestText = '';
    this.emittedFinal = false;
    if (this.callbacks) {
      this.callbacks.onPartialText('');
      this.callbacks.onStateChange(true, '正在启动麦克风…');
    }
    try {
      const eng = await this.ensureEngine();
      this.sessionCounter += 1;
      this.sessionId = `hish_${Date.now()}_${this.sessionCounter}`;
      const audioInfo: speechRecognizer.AudioInfo = {
        audioType: 'pcm',
        sampleRate: 16000,
        soundChannel: 1,
        sampleBit: 16
      };
      const startParams: speechRecognizer.StartParams = {
        sessionId: this.sessionId,
        audioInfo: audioInfo,
        extraParams: {
          'recognitionMode': 0,
          'vadBegin': 3000,
          'vadEnd': 5000,
          'maxAudioDuration': 60000
        }
      };
      eng.startListening(startParams);
    } catch (e) {
      this.listening = false;
      const err = e as BusinessError;
      hilog.error(DOMAIN, TAG, 'start failed: %{public}d %{public}s', err.code, err.message);
      if (this.callbacks) {
        this.callbacks.onStateChange(false, `启动失败(${err.code}): ${err.message}`);
      }
    }
  }

  stop(): void {
    if (!this.listening) {
      return;
    }
    this.listening = false;
    if (this.callbacks) {
      this.callbacks.onStateChange(false, '识别中…');
    }
    if (this.engine && this.sessionId.length > 0) {
      try {
        this.engine.finish(this.sessionId);
      } catch (e) {
        const err = e as BusinessError;
        hilog.error(DOMAIN, TAG, 'finish failed: %{public}d %{public}s', err.code, err.message);
        this.flushFinal();
      }
    }
  }

  destroy(): void {
    this.listening = false;
    if (this.engine) {
      try {
        this.engine.shutdown();
      } catch (_e) {
        // ignore
      }
      this.engine = undefined;
    }
  }
}

export const voiceService = new VoiceService();
