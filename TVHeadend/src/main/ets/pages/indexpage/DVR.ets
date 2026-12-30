import {get_dvr,get_DVR_profile,DvrConfigGridResponse,DvrProfile} from '../../tools/get_DVR'
import {DvrListItem,DVRtab} from '../../model/InterFace'
import { TextSystem, TitleStyle} from "../../view/style"
import {DVRBtnBuilder} from "../../tools/ButtomBuilder"
import { readPreferences } from '../../tools/get_epg';
import pasteboard from '@ohos.pasteboard';
import promptAction from '@ohos.promptAction';
import { Loading } from '../../view/Loading';
import { common, Want } from "@kit.AbilityKit";
import { router } from "@kit.ArkUI";
import {http} from '@kit.NetworkKit'
import { BusinessError } from "@kit.BasicServicesKit";

@Component
export struct DVR{

  @State isRefreshing: boolean = false;
  @State DVR:Array<object>=[];
  @State DVR_upcoming:Array<object>=[];
  @State DVR_failed:Array<object>=[];
  @State DVR_removed:Array<object>=[];
  @State currentIndex:number=0;
  @State currentDVRTabIndex:number=0;
  @State DvrProfile:DvrProfile[]=[];
  @Consume @Watch('onTabChanged') currentTabIndex: number;
  private async  copyLink(url:string,title:string): Promise<void>{
    try {
      const link=await readPreferences('tvheadend_config',`play/ticket/${url}?title=${title}`)
      const pb = pasteboard.getSystemPasteboard();
      const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, link);
      await pb.setData(data);
      promptAction.showToast({ message: '已复制到剪贴板', duration: 1500 });
    }catch (e){
      promptAction.showToast({ message: '失败', duration: 1500 });
    }
  }
  /** 跳转到内置播放器播放录像 */
  async playRecording(url:string,title:string){
    try{
      const link=await readPreferences('tvheadend_config',`play/ticket/${url}?title=${title}`)
      router.pushUrl({url:'pages/Player',params:{url:link,title:title}})
    }catch (e){
      promptAction.showToast({ message: '获取播放地址失败', duration: 1500 });
    }
  }
  // 2. 真正的回调，名字任意，只要和 @Watch 里写的一样
  onTabChanged() {
    if (this.currentTabIndex === 1) {   // 0 对应 EPG 页签
      this.loadDVR();              // 相当于 onPageShow
    }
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
  private async loadDVR(){
    try {
      const dvrList_finished = await get_dvr('_finished');
      this.DVR=dvrList_finished;
      const dvrList_upcoming = await get_dvr('_upcoming');
      this.DVR_upcoming=dvrList_upcoming;
      const dvrList_failed = await get_dvr('_failed');
      this.DVR_failed=dvrList_failed;
      const dvrList_removed = await get_dvr('_removed');
      this.DVR_removed=dvrList_removed;
      const dvrProfile=await get_DVR_profile()
      this.DvrProfile=dvrProfile
    }catch ( error){
      console.error('获取DVR列表失败:', error);
    }
  }

  async Delete_Rec(uuid:string,mode:number){
    const url=await readPreferences('tvheadend_config',`api/dvr/entry/remove?uuid=${uuid}`)
    const httpReq: http.HttpRequest = http.createHttp();
    try {
      const response: http.HttpResponse = await httpReq.request(url,{method: http.RequestMethod.GET})
      if (response.responseCode===200){
        this.RefreshDVR(mode)
        promptAction.showToast({ message: '删除成功', duration: 1500 });
      }
    }catch (e) {
      promptAction.showToast({ message: '删除失败', duration: 1500 });
      console.error('删除DVR列表失败:', e);
    } finally {
      httpReq.destroy();
    }
  }

  async RefreshDVR(mode:number){
    this.isRefreshing=true;
    this.loadDVR();
    console.info(`刷新成功${mode}`)
    this.isRefreshing=false;
  }
  @Builder channel_bar(text:string,index:number){
    Column(){
      Row(){Text(text).fontSize(19).fontColor(this.currentDVRTabIndex===index ? $r('app.color.grayact') : $r('app.color.gray')).margin({left:10,right:10,top:5,bottom:5}).align(Alignment.Center)}.width('100%').justifyContent(FlexAlign.Center)

    }.backgroundColor(this.currentDVRTabIndex===index ? $r('app.color.primary_main') : Color.Transparent).borderRadius(99).animation({ duration: 200})
  }
  @Builder DVRBuilder(copy:boolean,mode:number){
    Refresh({refreshing:this.isRefreshing}){
      List(){
        if (mode===0){
          ForEach(this.DVR, (item:DvrListItem)=>{
            ListItem() {
              Column() {
                Column(){
                  Row(){}
                  Row(){if (item.title.chi===''){TitleStyle({text:'',level:5})}else {TitleStyle({text:item.title.chi,level:5})}}.width('100%')
                  Row(){if (item.title.eng===''){TitleStyle({text:'',level:5})}else {TitleStyle({text:item.title.eng,level:5})}}.width('100%')
                  // Row(){if (item.subtitle.eng===''){TitleStyle({text:'',level:5})}else {TitleStyle({text:item.subtitle.eng,level:5})}}.width('100%')
                  Row(){TitleStyle({text:item.disp_extratext,level:3})}.width('100%')
                  Row(){
                    if (copy===true) {
                      DVRBtnBuilder({copy_click:()=>this.copyLink(item.url,item.title.chi),play_click:()=>{this.playRecording(item.url,item.title.chi)},del:()=>{this.Delete_Rec(item.uuid,0)}})
                    }else {}
                  }.width('100%').margin({top:5}).justifyContent(FlexAlign.SpaceBetween)
                }.width('95%').padding(10)
              }.width('100%').justifyContent(FlexAlign.Center).padding({top:5}).backgroundColor($r('app.color.white')).borderRadius(10)

            }.margin({top:5,bottom:5}).width('100%').padding({left:12,right:12})
          })
        }else if (mode===1){
          ForEach(this.DVR_upcoming, (item:DvrListItem)=>{
            ListItem() {
              Column() {
                Column(){
                  Row(){}
                  Row(){if (item.title.chi===''){TitleStyle({text:'',level:5})}else {TitleStyle({text:item.title.chi,level:5})}}.width('100%')
                  Row(){if (item.title.eng===''){TitleStyle({text:'',level:5})}else {TitleStyle({text:item.title.eng,level:5})}}.width('100%')
                  // Row(){if (item.subtitle.eng===''){TitleStyle({text:'',level:5})}else {TitleStyle({text:item.subtitle.eng,level:5})}}.width('100%')
                  Row(){TitleStyle({text:item.disp_extratext,level:3})}.width('100%')
                  Row(){
                    if (copy===true) {
                      DVRBtnBuilder({copy_click:()=>this.copyLink(item.url,item.title.chi)})
                    }else {}
                  }.width('100%').margin({top:5}).justifyContent(FlexAlign.SpaceBetween)
                }.width('95%').padding(10)
              }.width('100%').justifyContent(FlexAlign.Center).padding({top:5}).backgroundColor($r('app.color.white')).borderRadius(10)

            }.margin({top:5,bottom:5}).width('100%').padding({left:12,right:12})
          })
        }else if (mode===2){
          ForEach(this.DVR_failed, (item:DvrListItem)=>{
            ListItem() {
              Column() {
                Column(){
                  Row(){}
                  Row(){if (item.title.chi===''){TitleStyle({text:'',level:5})}else {TitleStyle({text:item.title.chi,level:5})}}.width('100%')
                  Row(){if (item.title.eng===''){TitleStyle({text:'',level:5})}else {TitleStyle({text:item.title.eng,level:5})}}.width('100%')
                  // Row(){if (item.subtitle.eng===''){TitleStyle({text:'',level:5})}else {TitleStyle({text:item.subtitle.eng,level:5})}}.width('100%')
                  Row(){TitleStyle({text:item.disp_extratext,level:3})}.width('100%')
                  Row(){
                    if (copy===true) {
                      DVRBtnBuilder({copy_bool:false,play_bool:false,del:()=>{this.Delete_Rec(item.uuid,2)}})
                    }else {}
                  }.width('100%').margin({top:5}).justifyContent(FlexAlign.SpaceBetween)
                }.width('95%').padding(10)
              }.width('100%').justifyContent(FlexAlign.Center).padding({top:5}).backgroundColor($r('app.color.white')).borderRadius(10)

            }.margin({top:5,bottom:5}).width('100%').padding({left:12,right:12})
          })
        }else if (mode===3){
          ForEach(this.DVR_removed, (item:DvrListItem)=>{
            ListItem() {
              Column() {
                Column(){
                  Row(){}
                  Row(){if (item.title.chi===''){TitleStyle({text:'',level:5})}else {TitleStyle({text:item.title.chi,level:5})}}.width('100%')
                  Row(){if (item.title.eng===''){TitleStyle({text:'',level:5})}else {TitleStyle({text:item.title.eng,level:5})}}.width('100%')
                  // Row(){if (item.subtitle.eng===''){TitleStyle({text:'',level:5})}else {TitleStyle({text:item.subtitle.eng,level:5})}}.width('100%')
                  Row(){TitleStyle({text:item.disp_extratext,level:3})}.width('100%')
                  Row(){
                    if (copy===true) {
                      DVRBtnBuilder({copy_click:()=>this.copyLink(item.url,item.title.chi)})
                    }else {}
                  }.width('100%').margin({top:5}).justifyContent(FlexAlign.SpaceBetween)
                }.width('95%').padding(10)
              }.width('100%').justifyContent(FlexAlign.Center).padding({top:5}).backgroundColor($r('app.color.white')).borderRadius(10)

            }.margin({top:5,bottom:5}).width('100%').padding({left:12,right:12})
          })
        }
      }.sticky(StickyStyle.Header).backgroundColor($r('app.color.background_sec')).padding({top:10}).borderRadius(10).height('100%')
    }.onRefreshing(()=>{this.RefreshDVR(mode)}).height('100%')
  }
  build() {
    Column(){
      Row(){
        TextSystem({text:$r("app.string.DVR"),level:1,bold:FontWeight.Bold,txtalign:TextAlign.Center}).margin({top:5,bottom:5}).width('100%')
      }.backgroundColor($r('app.color.white'))
      Column() {
        if (this.DVR.length > 0) {
          Tabs({ barPosition: BarPosition.Start }) {
            TabContent() {
              this.DVRBuilder(true, 0)
            }.tabBar(this.channel_bar('完成', 0))

            TabContent() {
              this.DVRBuilder(false, 1)
            }.tabBar(this.channel_bar('预约', 1))

            TabContent() {
              this.DVRBuilder(true, 2)
            }.tabBar(this.channel_bar('错误', 2))

            TabContent() {
              this.DVRBuilder(false, 3)
            }.tabBar(this.channel_bar('已删除', 3))
          }.onChange((idx: number) => this.currentDVRTabIndex = idx)
        } else {
          Loading({ countdown: 5 })
        }
      }.layoutWeight(1)
    }.justifyContent(FlexAlign.Center).backgroundColor($r('app.color.white')).height('100%')
  }
}

// 预览专用父组件:DVR 通过 @Consume 获取页签索引,预览器不允许直接预览,
// 需要由本组件 @Provide 提供初始值后再预览。仅用于预览器,不参与路由。
@Entry
@Component
struct DVRPreview {
  @Provide currentTabIndex: number = 2;
  build() {
    Column() {
      DVR()
    }.width('100%').height('100%').backgroundColor($r('app.color.background_sec'))
  }
}