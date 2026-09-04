import { AbilityConstant, Configuration, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { pushService } from '@kit.PushKit';

const DOMAIN = 0x0000;

export default class TVHeadendAbility extends UIAbility {
  async onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): Promise<void> {
    this.context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onCreate');
    try {
      const pushToken:string=await pushService.getToken()
      hilog.info(0x0000, 'testTag', 'pushToken:%{public}s', pushToken)
    }catch (e){
      hilog.error(DOMAIN, 'testTag', 'Failed to get pushToken. Cause: %{public}s', JSON.stringify(e));
    }
  }

  onDestroy(): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onDestroy');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    // Main window is created, set main page for this ability

    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onWindowStageCreate');

    // 沉浸式:全屏布局让内容延伸到状态栏与导航条(小白条)区域
    windowStage.getMainWindow((err: BusinessError, data) => {
      if (err.code) {
        hilog.error(DOMAIN, 'testTag', 'Failed to get main window. Cause: %{public}s', JSON.stringify(err));
        return;
      }
      const win: window.Window = data;
      win.setWindowLayoutFullScreen(true).then(() => {
        // 记录状态栏高度(px),供页面做顶部避让
        try {
          const systemArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
          AppStorage.setOrCreate('statusBarHeightPx', systemArea.topRect.height);
        } catch (e) {
          hilog.error(DOMAIN, 'testTag', 'Failed to get avoid area. Cause: %{public}s', JSON.stringify(e));
        }
        hilog.info(DOMAIN, 'testTag', '%{public}s', 'Succeeded in setting full-screen layout.');
      }).catch((e: BusinessError) => {
        hilog.error(DOMAIN, 'testTag', 'Failed to set full-screen layout. Cause: %{public}s', JSON.stringify(e));
      });

      // 系统栏背景全透明
      win.setWindowSystemBarProperties({
        statusBarColor: '#00000000',
        navigationBarColor: '#00000000'
      }).catch((e: BusinessError) => {
        hilog.error(DOMAIN, 'testTag', 'Failed to set system bar properties. Cause: %{public}s', JSON.stringify(e));
      });
      // 系统栏文字/图标颜色按当前颜色模式设置(跟随系统时不指定,交给系统默认)
      this.applySystemBarContentColor(this.context.config?.colorMode);
    });

    windowStage.loadContent('pages/Index', (err) => {
      if (err.code) {
        hilog.error(DOMAIN, 'testTag', 'Failed to load the content. Cause: %{public}s', JSON.stringify(err));
        return;
      }
      hilog.info(DOMAIN, 'testTag', 'Succeeded in loading the content.');
    });
  }

  private applySystemBarContentColor(colorMode?: ConfigurationConstant.ColorMode): void {
    window.getLastWindow(this.context).then((win: window.Window) => {
      const props: window.SystemBarProperties = {};
      if (colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK ||
        colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT) {
        const contentColor: string =
          colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK ? '#FFFFFFFF' : '#FF000000';
        props.statusBarContentColor = contentColor;
        props.navigationBarContentColor = contentColor;
      }
      win.setWindowSystemBarProperties(props).catch((e: BusinessError) => {
        hilog.error(DOMAIN, 'testTag', 'Failed to set system bar content color. Cause: %{public}s', JSON.stringify(e));
      });
    });
  }

  onConfigurationUpdate(newConfig: Configuration): void {
    // 系统主题切换后同步系统栏文字/图标颜色
    this.applySystemBarContentColor(newConfig.colorMode);
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onConfigurationUpdate');
  }

  onWindowStageDestroy(): void {
    // Main window is destroyed, release UI related resources
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onWindowStageDestroy');
  }

  onForeground(): void {
    // Ability has brought to foreground
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onForeground');
  }

  onBackground(): void {
    // Ability has back to background
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onBackground');
  }
}