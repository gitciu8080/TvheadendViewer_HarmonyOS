import {EPG} from "./indexpage/EPG"
import {DVR} from "./indexpage/DVR"
import {Home} from "./indexpage/Home"
import {TV} from "./indexpage/WatchTV"
import {setting} from "./indexpage/Setting"
import { HdsTabs, hdsMaterial } from '@kit.UIDesignKit';

@Entry
@Component
struct MainPage {
  @Provide currentTabIndex: number = 2;
  // 状态栏高度(px),由 TVHeadendAbility 全屏布局后写入,用于顶部避让
  @StorageProp('statusBarHeightPx') statusBarHeightPx: number = 0;
  // 沉浸光感材质:设备不支持 IMMERSIVE 时自动降级为系统自适应材质
  @State materialType: hdsMaterial.MaterialType = hdsMaterial.MaterialType.IMMERSIVE;
  @State materialLevel: hdsMaterial.MaterialLevel = hdsMaterial.MaterialLevel.EXQUISITE;

  aboutToAppear(): void {
    try {
      const supported: Array<hdsMaterial.MaterialType> = hdsMaterial.getSystemMaterialTypes();
      if (supported.indexOf(hdsMaterial.MaterialType.IMMERSIVE) < 0) {
        this.materialType = hdsMaterial.MaterialType.ADAPTIVE;
        this.materialLevel = hdsMaterial.MaterialLevel.ADAPTIVE;
      }
    } catch (err) {
      this.materialType = hdsMaterial.MaterialType.ADAPTIVE;
      this.materialLevel = hdsMaterial.MaterialLevel.ADAPTIVE;
    }
  }

  // 自定义页签:图标+文字,激活色跟随应用主题色 primary_main
  @Builder
  tabItemBuilder(icon: Resource, iconSelected: Resource, label: string, index: number) {
    Column() {
      SymbolGlyph(this.currentTabIndex === index ? iconSelected : icon)
        .fontSize(24)
        .fontColor([this.currentTabIndex === index ? $r('app.color.primary_main')
          : $r('sys.color.ohos_id_color_bottom_tab_icon_off')])
      Text(label)
        .fontSize(12)
        .margin({ top: 2 })
        .fontColor(this.currentTabIndex === index ? $r('app.color.primary_main')
          : $r('sys.color.ohos_id_color_bottom_tab_icon_off'))
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
  }

  build() {
    // 全屏窗口:背景铺满整屏(含状态栏/小白条区域),顶部按状态栏高度避让
    Column() {
      HdsTabs({ barPosition: BarPosition.End, index: this.currentTabIndex }) {
        TabContent() {
          EPG().backgroundColor($r('app.color.background_sec')).width("100%").height('100%')
        }.tabBar(this.tabItemBuilder($r('sys.symbol.calendar'), $r('sys.symbol.calendar_fill'), '节目表', 0))

        TabContent() {
          DVR().backgroundColor($r('app.color.background_sec')).width("100%").height('100%')
        }.tabBar(this.tabItemBuilder($r('sys.symbol.record_circle'), $r('sys.symbol.record_circle'), '录像机', 1))

        TabContent() {
          Home().backgroundColor($r('app.color.background_sec')).width("100%").height('100%')
        }.tabBar(this.tabItemBuilder($r('sys.symbol.house'), $r('sys.symbol.house_fill'), '主页', 2))

        TabContent() {
          TV().backgroundColor($r('app.color.background_sec')).width("100%").height('100%')
        }.tabBar(this.tabItemBuilder($r('sys.symbol.waveform_tv'), $r('sys.symbol.waveform_tv'), '电视', 3))

        TabContent() {
          setting().backgroundColor($r('app.color.background_sec')).width("100%").height('100%')
        }.tabBar(this.tabItemBuilder($r('sys.symbol.gearshape'), $r('sys.symbol.gearshape_fill'), '设置', 4))
      }
      .height('100%')
      .vertical(false)
      .barPosition(BarPosition.End)
      .barOverlap(true)
      .animationDuration(300)
      .onChange((idx: number) => this.currentTabIndex = idx)
      // 悬浮式页签 + 沉浸光感(参考 HDS 底部页签设计规范);全屏下从屏幕底边计,留出小白条区域
      .barFloatingStyle({
        barBottomMargin: 24,
        gradientMask: { maskColor: $r('app.color.tab_mask') },
        systemMaterialEffect: {
          materialType: this.materialType,
          materialLevel: this.materialLevel
        }
      })
    }
    .width('100%')
    .height('100%')
    // 顶部状态栏区域与页面标题栏同色(app.color.white 深浅色自动切换)
    .backgroundColor($r('app.color.white'))
    .padding({ top: px2vp(this.statusBarHeightPx) })
  }
}
