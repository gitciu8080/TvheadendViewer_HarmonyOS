import { DVRBtnBuilder, TVBtnBuilder } from "../../tools/ButtomBuilder";
import { getChannel, getProfile, readPreferences } from "../../tools/get_epg";
import { TextSystem, TitleStyle } from "../../view/style";
import pasteboard from '@ohos.pasteboard';
import promptAction from '@ohos.promptAction';
import { Loading } from "../../view/Loading";
import { preferences } from "@kit.ArkData";
import { router } from "@kit.ArkUI";
import { common, Want } from "@kit.AbilityKit";
import { BusinessError } from "@kit.BasicServicesKit";
import { AudioTrack, Media, Player, PlayerSurface, SubtitleTrack } from '@mpv-ohos/mpv-arkts'
interface ChannelListResponse {
  entries: Channel[];
}
interface Channel {
  key: string;   // 频道 UUID
  val: string;   // 频道名称
}

@Component

export struct TV{
  @State isRefreshing: boolean = false;
  @Consume @Watch('onTabChanged') currentTabIndex: number;
  @State channelList: Channel[]= [];
  /** 正在内嵌播放器中播放的频道名 */
  @State playTitle: string = '';
  /** 当前播放状态，用于切换播放/暂停图标 */
  @State isPlaying: boolean = false;
  /** 控制栏显隐状态，点击画面切换 */
  @State showControl: boolean = true;
  /** 轨道选择面板显隐 */
  @State showTrackPanel: boolean = false;
  /** 可用音轨 / 字幕列表快照，打开面板时刷新 */
  @State audioList: AudioTrack[] = [];
  @State subList: SubtitleTrack[] = [];
  /** 当前选中的音轨 / 字幕 id */
  @State curAudioId: string = '';
  @State curSubsId: string = '';
  /** mpv 播放器实例，管理视频的生命周期；destroy 后不可复用，切回页签时需整体重建 */
  private player: Player = new Player();
  /** 当前播放器实例是否可用（destroy 后置为 false，避免对已销毁实例二次 destroy） */
  private playerAlive: boolean = true;
  /** 是否处于"电视"页签：控制播放渲染层的挂载与卸载 */
  @State isTabActive: boolean = false;



  async channel(){
    this.channelList=await getChannel('tvheadend_config')

  }
  jumpToApp(bundleName: string) {
    try {
      // 创建Want对象，指定目标应用的BundleName
      const context=getContext(this) as common.UIAbilityContext
      const store:Want={
        uri:"store://appgallery.huawei.com/app/detail?id=com.aloereed.aloeplayer"
      }
      let want: Want = {
        bundleName: bundleName,
        abilityName: 'EntryAbility'
      };

      // 启动目标应用
      context.startAbility(want).then(() => {
        console.log('Successfully jumped to app: ' + bundleName);
      }).catch((err: BusinessError) => {
        context.startAbility(store)
        console.error('Failed to jump to app: ' + bundleName + ', error: ' + err);
      });
    } catch (error) {
      console.error('Exception occurred while jumping to app: ' + bundleName + ', error: ' + error);
    }
  }
  async Link(url:string){
    const profile= await getProfile()
    const link=await readPreferences('tvheadend_config',`play/ticket/stream/channel/${url}?profile=${profile}`)
    return link
  }
  private async  copyLink(url:string,title:string): Promise<void>{

    try {
      const link=await this.Link(url)
      const pb = pasteboard.getSystemPasteboard();
      const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, link);
      await pb.setData(data);
      promptAction.showToast({ message: '已复制到剪贴板', duration: 1500 });
    }catch (e){
      promptAction.showToast({ message: '失败', duration: 1500 });
    }
  }
  /** 在内嵌播放器中播放频道 */
  async playChannel(uuid:string,title:string){
    try{
      const link=await this.Link(uuid)
      this.playTitle=title
      this.onPlayClick(link)
    }catch (e){
      promptAction.showToast({ message: '获取播放地址失败', duration: 1500 });
    }
  }
  aboutToAppear(): void {
      this.channel()
      // 初始页签可能就是"电视"，同步一次渲染层挂载状态
      this.isTabActive = this.currentTabIndex === 3
  }
  onTabChanged() {
    if (this.currentTabIndex === 3) {   // 3 对应"电视"页签
      this.channel()            // 相当于 onPageShow
      // destroy 后的播放器不可复用：清掉旧实例并重建，PlayerSurface 重新挂载后拿到新实例
      if (this.playerAlive) {
        this.player.destroy()
      }
      this.player = new Player()
      this.playerAlive = true
      // 重新挂载渲染层；isPlaying=false 让界面回到纯黑"请点击播放"的待播状态
      this.isTabActive = true
      this.playTitle = ''
      this.isPlaying = false
      this.showTrackPanel = false
      this.showControl = true
    } else {
      this.player.destroy()
      this.playerAlive = false
      // 卸载渲染层并复位状态，释放解码资源
      this.isTabActive = false
      this.isPlaying = false
      this.showTrackPanel = false
    }
  }
  onPlayClick(url:string){
    if (url !== '') {
      this.player.open(new Media(url));
      this.isPlaying = true;
      this.showControl = true;
    }
  }
  /** 打开轨道面板时从播放器快照当前轨道状态 */
  openTrackPanel(){
    const st=this.player.state
    this.audioList=st?.tracks?.audio ?? []
    this.subList=st?.tracks?.subs ?? []
    this.curAudioId=st?.track?.audio?.id ?? ''
    this.curSubsId=st?.track?.subs?.id ?? ''
    this.showTrackPanel=true
  }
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
  @Builder ChannelListItem(){
    Refresh({refreshing:this.isRefreshing}){
      List(){
        ForEach(this.channelList, (item:Channel)=>{
          ListItem() {
            Column() {
              Column(){
                Row(){}
                Row(){TitleStyle({text:item.val,level:5})}.width('100%')
                Row(){
                  TVBtnBuilder({copy_click:()=>this.copyLink(item.key,item.val),play_click: ()=>{this.playChannel(item.key,item.val)},del:()=>{}})
                }.width('100%').margin({top:5}).justifyContent(FlexAlign.SpaceBetween)
              }.width('95%').padding(10)
            }.width('100%').justifyContent(FlexAlign.Center).padding({top:5}).backgroundColor($r('app.color.white')).borderRadius(10)

          }.margin({top:5,bottom:5}).width('100%').padding({left:12,right:12})
        })
      }.height('100%')
    }.onRefreshing(()=>{
      this.isRefreshing=true
      this.channel()
      this.isRefreshing=false}).layoutWeight(1)
}
  build() {
    Column(){
      Row(){
        TextSystem({text:'电视台列表',level:1,bold:FontWeight.Bold,txtalign:TextAlign.Center}).margin({top:5,bottom:5}).width('100%')
      }.backgroundColor($r('app.color.white')).border({ width: {top:0,left:0,right:0,bottom:2}, color: $r('app.color.gray'), style:{bottom:BorderStyle.Solid} })

      Stack(){
        // 仅在"电视"页签挂载渲染层；销毁重建后 PlayerSurface 全新挂载，surface 重新绑定新实例
        if (this.isTabActive) {
          PlayerSurface({ player: this.player, ignoreSafeArea: true })
            .width('100%')
            .height('100%')
        }
        // 全屏点击层：面板打开时点击关闭面板，否则切换控制栏
        Column(){
        }.width('100%').height('100%')
        .onClick(()=>{
          if (this.showTrackPanel){
            this.showTrackPanel=false
          }else {
            this.showControl=!this.showControl
          }
        })
        // 控制栏：播放/暂停 + 频道名 + 轨道入口
        if (this.showControl){
          Column(){
            Blank()
            Row({space:14}){
              Image(this.isPlaying ? $r('sys.media.ohos_ic_public_pause') : $r('sys.media.ohos_ic_public_play'))
                .width(26)
                .height(26)
                .fillColor(Color.White)
                .onClick(()=>{
                  this.player.playOrPause()
                  this.isPlaying=!this.isPlaying
                })
              Text(this.playTitle)
                .fontSize(13)
                .fontColor(Color.White)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .layoutWeight(1)
              Text('音轨/字幕')
                .fontSize(13)
                .fontColor(Color.White)
                .padding({ left: 8, right: 8, top: 4, bottom: 4 })
                .backgroundColor('#33FFFFFF')
                .borderRadius(14)
                .onClick(()=>{ this.openTrackPanel() })
            }.width('100%').padding({left:12,right:12,top:6,bottom:10}).alignItems(VerticalAlign.Center)
          }.width('100%').height('100%')
          .hitTestBehavior(HitTestMode.Transparent)
        }
        // 音轨/字幕选择面板
        if (this.showTrackPanel){
          Column(){
            Blank()
            this.trackPanel()
          }.width('100%').height('100%')
          .hitTestBehavior(HitTestMode.Transparent)
        }
        if (!this.isPlaying){
          TextSystem({text:'请点击播放',color:'white',txtalign:TextAlign.Center}).zIndex(1)
        }
      }.width('100%').height('30%').backgroundColor(Color.Black)

      if (this.channelList.length>0){
        this.ChannelListItem()
      }else {
        Loading({countdown:5})
      }

    }.height('100%')
  }
}

@Entry
@Component
struct TVPreview {
  @Provide currentTabIndex: number = 4;
  build() {
    Column() {
      TV()
    }.width('100%').height('100%').backgroundColor($r('app.color.background_sec'))
  }
}
