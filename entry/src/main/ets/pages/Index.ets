import { abilityAccessCtrl, common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';

@Entry
@Component
struct Index {
  @State testText: string = '';
  @State micStatus: string = '未检查';

  aboutToAppear(): void {
    this.requestMicPermission();
  }

  private requestMicPermission(): void {
    const ctx = getContext(this) as common.UIAbilityContext;
    const atManager = abilityAccessCtrl.createAtManager();
    atManager.requestPermissionsFromUser(ctx, ['ohos.permission.MICROPHONE']).then((res) => {
      const granted = res.authResults.length > 0 && res.authResults[0] === 0;
      this.micStatus = granted ? '麦克风已授权' : '麦克风未授权（请允许）';
    }).catch((err: BusinessError) => {
      this.micStatus = `权限请求失败(${err.code}): ${err.message}`;
    });
  }

  build() {
    Column({ space: 18 }) {
      Text('HiSH 终端键盘')
        .fontSize(28)
        .fontWeight(FontWeight.Bold)
        .fontColor('#F0F6FC')

      Text('终端控制键 + 快捷指令 + 按住语音输入')
        .fontSize(15)
        .fontColor('#9BA4B5')

      Column({ space: 8 }) {
        Text('启用方法：')
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor('#F0F6FC')
          .width('100%')
        Text('1. 点击下方按钮授权麦克风权限（用于按住语音输入）')
          .fontSize(14)
          .fontColor('#CCCCCC')
          .width('100%')
        Text('2. 打开 系统设置 → 系统 → 语言和输入法 → 输入法，启用并切换「HiSH 终端键盘」')
          .fontSize(14)
          .fontColor('#CCCCCC')
          .width('100%')
        Text(`麦克风状态：${this.micStatus}`)
          .fontSize(14)
          .fontColor('#7EE787')
          .width('100%')
      }
      .width('88%')
      .padding(16)
      .backgroundColor('#1B2028')
      .borderRadius(12)

      Button('授权麦克风权限')
        .width('88%')
        .height(48)
        .fontSize(16)
        .fontColor('#FFFFFF')
        .backgroundColor('#1F6FEB')
        .borderRadius(10)
        .onClick(() => { this.requestMicPermission(); })

      TextInput({ placeholder: '点此测试键盘或语音输入...', text: this.testText })
        .width('88%')
        .height(48)
        .fontColor('#F0F6FC')
        .placeholderColor('#6E7681')
        .backgroundColor('#252A34')
        .borderRadius(10)
        .onChange((val: string) => {
          this.testText = val;
        })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .backgroundColor('#111318')
  }
}
