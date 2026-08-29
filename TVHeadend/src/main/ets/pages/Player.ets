import { router, window } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { AudioTrack, Media, Player, PlayerSurface, SubtitleTrack } from '@mpv-ohos/mpv-arkts';

/**
 * 视频播放页面(横屏)
 *
 * 从路由传入视频URL和标题，通过 mpv-arkts 实现视频流播放。
 * 进入页面自动切换横屏并开启沉浸式（全屏布局 + 隐藏状态栏/小白条），返回时恢复。
 * 提供顶部导航栏、进度条拖动、播放/暂停控制和音轨/字幕选择。
 */
@Entry
@Component
struct PlayerPage {
  /** 视频流地址，由路由参数传入 */
  @State url: string = '';
  /** 视频标题，由路由参数传入 */
  @State title: string = '';
  /** 当前播放状态，用于切换播放/暂停图标 */
  @State isPlaying: boolean = false;
  /** 控制栏显隐状态，点击画面切换 */
  @State showControl: boolean = true;
  /** 播放进度(秒)，由定时器从播放器状态同步 */
  @State positiona: number = 0;
  /** 总时长(秒)，直播流为 0 时隐藏进度条 */
  @State duration: number = 0;
  /** 正在拖动进度条，拖动期间暂停进度同步避免回跳 */
  @State isSeeking: boolean = false;
  /** 轨道选择面板显隐 */
  @State showTrackPanel: boolean = false;
  /** 可用音轨 / 字幕列表快照，打开面板时刷新 */
  @State audioList: AudioTrack[] = [];
  @State subList: SubtitleTrack[] = [];
  /** 当前选中的音轨 / 字幕 id */
  @State curAudioId: string = '';
  @State curSubsId: string = '';
  /** mpv 播放器实例，管理视频的生命周期 */
  private player: Player = new Player();
  /** 进度同步定时器 */
  private progressTimer: number = -1;

  /** 页面创建时：读取路由参数、开始播放、开启横屏和进度同步 */
  aboutToAppear(): void {
    const params = router.getParams() as Record<string, Object>;
    this.url = params?.['url'] as string || '';
    this.title = params?.['title'] as string || '';
    if (this.url !== '') {
      this.player.open(new Media(this.url));
      this.isPlaying = true;
    }
    // mpv 状态类是 @ObservedV2，V1 组件观察不到，用定时器轮询同步
    this.progressTimer = setInterval(() => { this.refreshProgress() }, 500);
    // 进入页面自动横屏，并开启沉浸式：全屏布局 + 隐藏状态栏/导航栏(小白条)
    window.getLastWindow(getContext(this)).then((win: window.Window) => {
      win.setPreferredOrientation(window.Orientation.LANDSCAPE).catch((err: BusinessError) => {
        console.error('设置横屏失败:', err);
      });
      // 全屏布局让画面延伸到状态栏/小白条区域之下
      win.setWindowLayoutFullScreen(true).catch((err: BusinessError) => {
        console.error('设置全屏布局失败:', err);
      });
      // 隐藏状态栏和导航栏(含小白条)，避免横屏时底部留下非沉浸区域
      win.setWindowSystemBarEnable([]).catch((err: BusinessError) => {
        console.error('隐藏系统栏失败:', err);
      });
    }).catch((err: BusinessError) => {
      console.error('获取窗口失败:', err);
    });
  }

  /** 页面销毁时：释放播放器、停掉定时器并恢复竖屏和系统栏 */
  aboutToDisappear(): void {
    this.player.destroy();
    if (this.progressTimer !== -1) {
      clearInterval(this.progressTimer);
      this.progressTimer = -1;
    }
    window.getLastWindow(getContext(this)).then((win: window.Window) => {
      win.setPreferredOrientation(window.Orientation.UNSPECIFIED).catch((err: BusinessError) => {
        console.error('恢复屏幕方向失败:', err);
      });
      // 退出沉浸式，恢复状态栏/导航栏和常规布局
      win.setWindowLayoutFullScreen(false).catch((err: BusinessError) => {
        console.error('恢复窗口布局失败:', err);
      });
      win.setWindowSystemBarEnable(['status', 'navigation']).catch((err: BusinessError) => {
        console.error('恢复系统栏失败:', err);
      });
    }).catch((err: BusinessError) => {
      console.error('获取窗口失败:', err);
    });
  }

  /** 从播放器状态同步进度和播放状态 */
  refreshProgress(): void {
    if (this.isSeeking) {
      return
    }
    const st = this.player.state
    this.duration = st?.duration ?? 0
    this.positiona = st?.position ?? 0
    this.isPlaying = st?.playing ?? this.isPlaying
  }

  /** 秒数格式化为 h:mm:ss 或 mm:ss */
  formatTime(sec: number): string {
    const total = Math.max(0, Math.floor(sec));
    const h = Math.floor(total / 3600);
    const m = Math.floor((total % 3600) / 60);
    const s = total % 60;
    const mm = (m < 10 ? '0' : '') + m;
    const ss = (s < 10 ? '0' : '') + s;
    if (h > 0) {
      return `${h}:${mm}:${ss}`;
    }
    return `${mm}:${ss}`;
  }

  /** 打开轨道面板时从播放器快照当前轨道状态 */
  openTrackPanel(): void {
    const st = this.player.state
    this.audioList = st?.tracks?.audio ?? []
    this.subList = st?.tracks?.subs ?? []
    this.curAudioId = st?.track?.audio?.id ?? ''
    this.curSubsId = st?.track?.subs?.id ?? ''
    this.showTrackPanel = true
  }

  /** 轨道显示名：title → lang → codec → 轨道 N */
  trackName(t: AudioTrack | SubtitleTrack, index: number): string {
    if (t.title && t.title !== '') {
      return t.title
    }
    if (t.lang && t.lang !== '') {
      return t.lang
    }
    if (t.codec && t.codec !== '') {
      return t.codec
    }
    return `轨道 ${index + 1}`
  }

  @Builder trackPanel(){
    Column({space:2}){
      Text('音轨').fontSize(15).fontWeight(FontWeight.Bold).fontColor(Color.White).width('100%')
      if (this.audioList.length===0){
        Text('暂无可用音轨').fontSize(13).fontColor('#99FFFFFF').width('100%').padding({top:4,bottom:4})
      }else {
        ForEach(this.audioList,(t:AudioTrack,idx:number)=>{
          Row(){
            Text(this.trackName(t,idx)).fontSize(14).fontColor(Color.White).maxLines(1).layoutWeight(1)
            if (this.curAudioId===t.id){
              Text('✓').fontSize(15).fontWeight(FontWeight.Bold).fontColor($r('app.color.primary_main'))
            }
          }.width('100%').padding({top:8,bottom:8})
          .onClick(()=>{
            this.player.setAudioTrack(t)
            this.curAudioId=t.id
          })
        },(t:AudioTrack)=>t.id)
      }
      Divider().color('#33FFFFFF').margin({top:8,bottom:8})
      Text('字幕').fontSize(15).fontWeight(FontWeight.Bold).fontColor(Color.White).width('100%')
      Row(){
        Text('关闭字幕').fontSize(14).fontColor(Color.White).layoutWeight(1)
        if (this.curSubsId===''){
          Text('✓').fontSize(15).fontWeight(FontWeight.Bold).fontColor($r('app.color.primary_main'))
        }
      }.width('100%').padding({top:8,bottom:8})
      .onClick(()=>{
        this.player.disableSubtitleTrack()
        this.curSubsId=''
      })
      if (this.subList.length===0){
        Text('暂无可用字幕').fontSize(13).fontColor('#99FFFFFF').width('100%').padding({top:4,bottom:4})
      }else {
        ForEach(this.subList,(t:SubtitleTrack,idx:number)=>{
          Row(){
            Text(this.trackName(t,idx)).fontSize(14).fontColor(Color.White).maxLines(1).layoutWeight(1)
            if (this.curSubsId===t.id){
              Text('✓').fontSize(15).fontWeight(FontWeight.Bold).fontColor($r('app.color.primary_main'))
            }
          }.width('100%').padding({top:8,bottom:8})
          .onClick(()=>{
            this.player.setSubtitleTrack(t)
            this.curSubsId=t.id
          })
        },(t:SubtitleTrack)=>t.id)
      }
    }
    .width('100%')
    .padding(16)
    .backgroundColor('#E6000000')
    .borderRadius({ topLeft: 12, topRight: 12 })
    // 吞掉面板内部的点击，避免误触关闭
    .onClick(()=>{})
  }

  build() {
    Stack() {
      // ── 视频渲染层 ──
      PlayerSurface({ player: this.player, ignoreSafeArea: true })
        .width('100%')
        .height('100%')

      // ── 全屏透明点击层：面板打开时点击关闭面板，否则切换控制栏显隐 ──
      Column() {
      }
        .width('100%')
        .height('100%')
        .onClick(() => {
          if (this.showTrackPanel) {
            this.showTrackPanel = false
          } else {
            this.showControl = !this.showControl
          }
        })

      // ── 控制栏（可显隐）──
      if (this.showControl) {
        Column() {
          // 顶部栏：返回按钮 + 视频标题
          Row() {
            Image($r('sys.media.ohos_ic_back'))
              .width(24)
              .height(24)
              .fillColor(Color.White)
              .onClick(() => {
                router.back();
              })
            Text(this.title)
              .fontSize(18)
              .fontColor(Color.White)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .margin({ left: 10 })
              .layoutWeight(1)
          }
          .width('100%')
          .padding({ left: 12, right: 12, top: 10, bottom: 10 })

          // 弹性空间，将底部控制推到下方
          Blank()

          // 进度条：直播流没有时长(duration=0)时隐藏
          if (this.duration > 0) {
            Row() {
              Text(this.formatTime(this.positiona))
                .fontSize(12)
                .fontColor(Color.White)
              Slider({ value: this.positiona, min: 0, max: this.duration })
                .layoutWeight(1)
                .margin({ left: 8, right: 8 })
                .onChange((value: number, mode: SliderChangeMode) => {
                  if (mode === SliderChangeMode.Begin) {
                    this.isSeeking = true
                  }
                  this.positiona = value
                  if (mode === SliderChangeMode.End || mode === SliderChangeMode.Click) {
                    this.player.seek(value)
                    this.isSeeking = false
                  }
                })
              Text(this.formatTime(this.duration))
                .fontSize(12)
                .fontColor(Color.White)
            }
            .width('100%')
            .padding({ left: 16, right: 16, bottom: 4 })
          }

          // 底部控制行：播放/暂停 + 轨道入口
          Row() {
            Image(this.isPlaying ? $r('sys.media.ohos_ic_public_pause') : $r('sys.media.ohos_ic_public_play'))
              .width(32)
              .height(32)
              .fillColor(Color.White)
              .onClick(() => {
                this.player.playOrPause();
                this.isPlaying = !this.isPlaying;
              })
            Blank()
            Text('音轨/字幕')
              .fontSize(13)
              .fontColor(Color.White)
              .padding({ left: 10, right: 10, top: 5, bottom: 5 })
              .backgroundColor('#33FFFFFF')
              .borderRadius(14)
              .onClick(() => {
                this.openTrackPanel()
              })
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 4, bottom: 16 })
        }
        .width('100%')
        .height('100%')
        // 控制栏设为透明穿透，不拦截下层点击事件
        .hitTestBehavior(HitTestMode.Transparent)
      }

      // ── 音轨/字幕选择面板 ──
      if (this.showTrackPanel) {
        Column(){
          Blank()
          this.trackPanel()
        }.width('100%').height('100%')
        .hitTestBehavior(HitTestMode.Transparent)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Color.Black)
  }
}
