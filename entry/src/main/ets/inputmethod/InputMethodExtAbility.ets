import { InputMethodExtensionAbility } from '@kit.IMEKit';
import { Want } from '@kit.AbilityKit';
import { keyboardService } from './KeyboardService';

export default class InputMethodExtAbility extends InputMethodExtensionAbility {
  onCreate(_want: Want): void {
    keyboardService.onCreate(this.context);
  }

  onDestroy(): void {
    keyboardService.onDestroy();
  }
}
