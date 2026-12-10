import { bundleManager } from '@kit.AbilityKit';
import { TasksViewModel } from '../../viewmodel/TasksViewModel';
import { DeviceViewModel } from '../../viewmodel/DeviceViewModel';
import { SettingsViewModel } from '../../viewmodel/SettingsViewModel';
import { DiscoverViewModel } from '../../viewmodel/DiscoverViewModel';
import {
  BROWSER_USER_AGENTS, DOWNLOAD_LOCATIONS, EDIT_QUALITIES, MATERIAL_LEVELS, MATERIAL_TYPES,
  PICTURE_QUALITIES, THEME_CHOICES
} from '../../model/SettingsOptions';
import { SiteLoginRecord } from '../../model/SiteLogin';
import { Font, Layout, Palette, Space } from '../../theme/Tokens';
import { ScreenMetrics } from '../../theme/Metrics';
import { Card, ListRow, SectionHead, SettingSelect } from '../Widgets';
import { SCREEN_INSETS } from '../../theme/Metrics';
import { Glyph } from '../Icons';
import { ROUTE_SETTINGS_DOWNLOAD, ROUTE_SETTINGS_APPEARANCE, ROUTE_SETTINGS_SYSTEM,
  ROUTE_SETTINGS_SECURITY, ROUTE_SETTINGS_EDIT, ROUTE_SETTINGS_DATA } from '../../model/Navigation';

const AUTO_LOCK_LABELS: string[] = ['立即', '1 分钟', '5 分钟', '15 分钟'];
const AUTO_LOCK_CHOICES: SelectOption[] =
  AUTO_LOCK_LABELS.map((label: string): SelectOption => ({ value: label }));
const AUTO_LOCK_MINUTES: number[] = [0, 1, 5, 15];
const CONCURRENCY_CHOICES: SelectOption[] = [
  { value: '1' }, { value: '2' }, { value: '3' }, { value: '4' }, { value: '5' },
  { value: '6' }, { value: '7' }, { value: '8' }, { value: '9' }, { value: '10' }
];

/** 设置首页和六个二级页共用现有控件及 ViewModel；category 为空时显示分类入口。 */
@ComponentV2
export struct SettingsScreen {
  @Require @Param scroller: Scroller;
  @Param category: string = '';
  @Param refreshRevision: number = 0;
  @Event onOpen: (route: string) => void = (route: string): void => {};
  @Require @Param settings: SettingsViewModel;
  @Require @Param device: DeviceViewModel;
  @Require @Param tasks: TasksViewModel;
  @Require @Param discover: DiscoverViewModel;
  @Local private appLockSwitchOn: boolean = false;
  @Local private appVersion: string = '';

  aboutToAppear(): void {
    this.appLockSwitchOn = this.settings.appLockEnabled;
    try {
      this.appVersion = bundleManager.getBundleInfoForSelfSync(
        bundleManager.BundleFlag.GET_BUNDLE_INFO_DEFAULT).versionName;
    } catch (error) {
      this.appVersion = '';
    }
  }

  private appVersionLabel(): string {
    return this.appVersion.length > 0 ? '图片下载管理 · ' + this.appVersion : '图片下载管理';
  }

  @Monitor('settings.appLockEnabled')
  private onAppLockSettingChanged(): void {
    this.appLockSwitchOn = this.settings.appLockEnabled;
  }

  // 安全区改读 V2 单例：@StorageProp 在 @ComponentV2 里非法（报 10905339）。

  /** 防窥保护那一行的说明：「开关开了」和「真的在保护我」必须能分清。 */
  private antiPeepHint(): string {
    if (!this.device.antiPeep) {
      return '检测到他人窥视时隐藏内容并顶部提醒';
    }
    return this.device.antiPeepReady()
      ? '已接入 · 检测到窥视时立即隐藏内容'
      : '未生效：' + this.device.antiPeepProblem;
  }

  /**
   * 智感握姿那一行的说明。
   *
   * 这一行原来**没有** aux，靠勾选时那一次 Toast 说「开没生效」；现在 Toast 去掉了，
   * 那句就必须落在这里 —— 否则设备不支持时用户只会看到一个开着的开关，什么都不知道。
   * 与「防窥保护」那一行同一个套路：关着写它能做什么，开着写「已接入」或「未生效：原因」。
   */
  private gripHint(): string {
    if (!this.device.grip) {
      return '主操作跟随握持手：左手握持时下载按钮换到左侧';
    }
    return this.device.gripSupported
      ? '已接入 · 主操作跟随握持手'
      : '未生效：' + this.device.gripProblem;
  }

  @Builder
  private categoryRow(route: string, glyph: string, title: string, summary: string) {
    ListRow({ glyph: glyph, heading: title, aux: summary,
      onAction: (): void => { this.onOpen(route); } }) {
      Glyph({ glyph: 'chevronRight', glyphSize: 16, glyphTone: Palette.fontSecondary })
    }
  }

  /** Recreate the overview when returning from HDS: hidden tab content is kept alive. */
  @Builder
  private categoryOverview() {
    Card({ pad: 0 }) {
      Column() {
        this.categoryRow(ROUTE_SETTINGS_DOWNLOAD, 'download', '下载与保存',
          this.settings.qualityLabel() + ' · ' + this.settings.locationLabel())
        Divider().color(Palette.divider).margin({ left: 60 })
        this.categoryRow(ROUTE_SETTINGS_APPEARANCE, 'sparkle', '外观与显示',
          THEME_CHOICES.label(this.settings.themeMode) + ' · 动图'
            + (this.settings.galleryAutoplay ? '自动播放' : '静止'))
        Divider().color(Palette.divider).margin({ left: 60 })
        this.categoryRow(ROUTE_SETTINGS_SYSTEM, 'grip', '系统特性',
          '智感握姿' + (this.device.grip ? '已开启' : '已关闭') + ' · 防窥'
            + (this.device.antiPeep ? '已开启' : '已关闭'))
        Divider().color(Palette.divider).margin({ left: 60 })
        this.categoryRow(ROUTE_SETTINGS_SECURITY, 'shield', '安全',
          '应用锁' + (this.settings.appLockEnabled ? '已开启 · ' + this.settings.autoLockLabel() : '已关闭')
            + (this.settings.loginSites.length > 0 ? ' · 网站登录 ' + this.settings.loginSites.length.toString() : ''))
        Divider().color(Palette.divider).margin({ left: 60 })
        this.categoryRow(ROUTE_SETTINGS_EDIT, 'brush', '编辑', this.settings.editQualityLabel())
        Divider().color(Palette.divider).margin({ left: 60 })
        this.categoryRow(ROUTE_SETTINGS_DATA, 'archive', '数据',
          this.settings.saveProblem.length > 0 ? this.settings.saveProblem : this.settings.usedLabel)
      }.width('100%')
    }
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Scroll(this.scroller) {
        Column({ space: Space.s16 }) {
          if (this.category.length === 0) {
            if (this.refreshRevision % 2 === 0) {
              this.categoryOverview()
            } else {
              this.categoryOverview()
            }
          }
          if (this.category === ROUTE_SETTINGS_DOWNLOAD) {
          Column({ space: Space.s8 }) {
            Card({ pad: 0 }) {
              Column() {
                ListRow({
                  glyph: 'image',
                  heading: '取图方式',
                  // aux 跟着档位走，讲清这一档会取网页里的哪个地址。
                  aux: this.settings.qualityHint()
                }) {
                  SettingSelect({
                    options: PICTURE_QUALITIES.selectOptions(),
                    selectedIndex: this.settings.qualityIndex(),
                    label: this.settings.qualityLabel(),
                    onPick: (index: number): void => {
                      this.settings.pickPictureQuality(index);
                    }
                  })
                }

                Divider().color(Palette.divider).margin({ left: 60 })

                ListRow({
                  glyph: 'archive',
                  heading: '默认保存位置',
                  // aux 跟着档位走：相册 / 自定义目录各有一句，投递失败时被原因顶掉。
                  aux: this.settings.locationHint() + '；下载前可为本次任务单独选择位置'
                }) {
                  // 与材质两行同一个下拉控件：三档「应用文件 / 系统相册 / 自定义目录」。
                  // 选「自定义目录」时会先拉起系统目录选择器，选到了才真正落档。
                  SettingSelect({
                    options: DOWNLOAD_LOCATIONS.selectOptions(),
                    selectedIndex: this.settings.locationIndex(),
                    label: this.settings.locationLabel(),
                    // 选了自定义目录又在选择器里取消时，靠这个号把控件刷回已提交的档位。
                    revision: this.settings.locationRevision,
                    onPick: (index: number): void => {
                      this.settings.pickDownloadLocation(index);
                    }
                  })
                }

                Divider().color(Palette.divider).margin({ left: 60 })

                ListRow({
                  glyph: 'wifi',
                  heading: '仅 Wi-Fi 下载',
                  aux: '只影响之后启动的任务；进行中的任务沿用原网络设置'
                }) {
                  Toggle({ type: ToggleType.Switch, isOn: this.settings.wifiOnly })
                    .onChange((value: boolean): void => {
                      this.settings.setWifiOnly(value);
                    })
                }

                Divider().color(Palette.divider).margin({ left: 60 })

                ListRow({
                  glyph: 'download',
                  heading: '同时下载数量',
                  aux: '超出的任务自动排队，范围 1–10'
                }) {
                  SettingSelect({
                    options: CONCURRENCY_CHOICES,
                    selectedIndex: this.tasks.concurrency - 1,
                    label: this.tasks.concurrency.toString(),
                    menuMaxHeight: 240,
                    onPick: (index: number): void => {
                      if (index >= 0 && index < CONCURRENCY_CHOICES.length) {
                        this.tasks.setConcurrency(index + 1);
                      }
                    }
                  })
                }
              }
              .width('100%')
            }
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          }

          if (this.category === ROUTE_SETTINGS_APPEARANCE) {
          Column({ space: Space.s8 }) {
            SectionHead({ heading: '外观' })
            Card({ pad: 0 }) {
              // 切深浅色时图标跟着换（sun ↔ moon），所以 glyph 必须是 @Param。
              ListRow({
                glyph: this.settings.themeMode === 'dark' ? 'moon' : 'sun',
                heading: '主题'
              }) {
                SettingSelect({
                  options: THEME_CHOICES.selectOptions(),
                  selectedIndex: THEME_CHOICES.index(this.settings.themeMode),
                  label: THEME_CHOICES.label(this.settings.themeMode),
                  onPick: (index: number): void => {
                    this.settings.pickTheme(index);
                  }
                })
              }
            }
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)

          Column({ space: Space.s8 }) {
            SectionHead({ heading: '显示效果', meta: 'HarmonyOS' })
            Card({ pad: 0 }) {
              Column() {
                ListRow({
                  glyph: 'sparkle',
                  heading: '沉浸光感',
                  aux: '自动使用设备支持的通透效果；关闭后使用普通背景'
                }) {
                  Toggle({ type: ToggleType.Switch, isOn: this.settings.lightEffect })
                    .selectedColor(Palette.brand)
                    .onChange((value: boolean): void => {
                      this.settings.setLightEffect(value);
                    })
                }

                Divider().color(Palette.divider).margin({ left: 60 })

                ListRow({
                  glyph: 'image',
                  heading: '图片动图自动播放',
                  aux: '图库与任务中可见的动图/实况会播放；关闭后只显示首帧'
                }) {
                  Toggle({ type: ToggleType.Switch, isOn: this.settings.galleryAutoplay })
                    .selectedColor(Palette.brand)
                    .onChange((value: boolean): void => {
                      this.settings.setGalleryAutoplay(value);
                    })
                }

                Divider().color(Palette.divider).margin({ left: 60 })

                ListRow({
                  glyph: 'image',
                  heading: 'HDR 显示',
                  aux: 'HDR 照片按高动态范围显示；关闭后回落 SDR'
                }) {
                  Toggle({ type: ToggleType.Switch, isOn: this.settings.hdrEnabled })
                    .selectedColor(Palette.brand)
                    .onChange((value: boolean): void => {
                      this.settings.setHdrEnabled(value);
                    })
                }

                Divider().color(Palette.divider).margin({ left: 60 })

                ListRow({
                  glyph: 'layers',
                  heading: '材质类型',
                  aux: '通透材质随背景与深浅色自适应'
                }) {
                  SettingSelect({
                    options: MATERIAL_TYPES.selectOptions(),
                    selectedIndex: this.settings.materialTypeIndex(),
                    label: MATERIAL_TYPES.label(this.settings.materialType),
                    onPick: (index: number): void => {
                      this.settings.pickMaterialType(index);
                    }
                  })
                }

                Divider().color(Palette.divider).margin({ left: 60 })

                ListRow({
                  glyph: 'sliders',
                  heading: '材质等级',
                  aux: '控制标题栏与底部栏；自适应由设备决定'
                }) {
                  SettingSelect({
                    options: MATERIAL_LEVELS.selectOptions(),
                    selectedIndex: this.settings.materialLevelIndex(),
                    label: this.settings.materialLevelLabel(),
                    onPick: (index: number): void => {
                      this.settings.pickMaterialLevel(index);
                    }
                  })
                }
              }
              .width('100%')
            }

          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          }

          if (this.category === ROUTE_SETTINGS_SYSTEM) {
          Column({ space: Space.s8 }) {
            Card({ pad: 0 }) {
              Column() {
                ListRow({
                  glyph: 'grip',
                  heading: '智感握姿',
                  // 不再弹 Toast，所以「开没生效」这句话必须常驻在这一行（见 gripHint）。
                  aux: this.gripHint()
                }) {
                  Toggle({ type: ToggleType.Switch, isOn: this.device.grip })
                    .selectedColor(Palette.brand)
                    .onChange((value: boolean): void => {
                      this.device.pickGrip(value);
                    })
                }

                Divider().color(Palette.divider).margin({ left: 60 })

                // 这一行保留辅助说明（智感握姿那行没有）：握姿的生效状态在发现页有胶囊可看，
                // 防窥的「已接入」没有第二个落点，必须在行内说清楚。
                ListRow({
                  glyph: 'shield',
                  heading: '防窥保护',
                  aux: this.antiPeepHint()
                }) {
                  Toggle({ type: ToggleType.Switch, isOn: this.device.antiPeep })
                    .selectedColor(Palette.brand)
                    .onChange((value: boolean): void => {
                      this.device.pickAntiPeep(value);
                    })
                }
              }
              .width('100%')
            }
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          }

          if (this.category === ROUTE_SETTINGS_SECURITY) {
          Column({ space: Space.s8 }) {
            Card({ pad: 0 }) {
              Column() {
                ListRow({ glyph: 'shield', heading: '应用锁',
                  aux: '打开应用时使用人脸、指纹或锁屏口令验证' }) {
                  Toggle({ type: ToggleType.Switch, isOn: this.appLockSwitchOn })
                    .selectedColor(Palette.brand)
                    .onChange((value: boolean): void => {
                      this.appLockSwitchOn = value;
                      this.settings.pickAppLock(value).then((enabled: boolean): void => {
                        this.appLockSwitchOn = enabled;
                      }).catch((): void => { this.appLockSwitchOn = this.settings.appLockEnabled; });
                    })
                }
                Divider().color(Palette.divider).margin({ left: 60 })
                ListRow({ glyph: 'clock', heading: '自动锁定',
                  aux: '切到后台时立即遮住内容；返回时按间隔决定是否重新认证' }) {
                  if (this.settings.appLockEnabled) {
                    SettingSelect({
                      options: AUTO_LOCK_CHOICES,
                      selectedIndex: this.settings.autoLockIndex(),
                      label: this.settings.autoLockLabel(),
                      onPick: (index: number): void => {
                        if (index >= 0 && index < AUTO_LOCK_MINUTES.length) {
                          this.settings.pickAutoLockMinutes(AUTO_LOCK_MINUTES[index]);
                        }
                      }
                    })
                  } else {
                    Text(this.settings.autoLockLabel())
                      .fontSize(Font.aux).fontColor(Palette.fontSecondary)
                  }
                }
              }.width('100%')
            }
            SectionHead({ heading: '网页登录' })
            Card({ pad: 0 }) {
              ListRow({ glyph: 'globe', heading: '浏览器 UA',
                aux: '仅修改网页识别标识，不更换 ArkWeb 内核，也不保证解除站点限制' }) {
                SettingSelect({
                  options: BROWSER_USER_AGENTS.selectOptions(),
                  selectedIndex: this.settings.browserUserAgentIndex(),
                  label: this.settings.browserUserAgentLabel(),
                  onPick: (index: number): void => {
                    this.settings.pickBrowserUserAgent(index);
                    this.discover.applyBrowserUserAgent();
                  }
                })
              }
            }
            SectionHead({ heading: '网站登录' })
            if (this.settings.loginSites.length > 0) {
              Card({ pad: 0 }) {
                Column() {
                  ForEach(this.settings.loginSites, (site: SiteLoginRecord, index: number) => {
                    if (index > 0) { Divider().color(Palette.divider).margin({ left: 60 }) }
                    ListRow({
                      glyph: 'globe',
                      heading: site.host,
                      aux: (site.keep ? '保持登录 · 关闭应用后仍保留' : '仅本次 · 关闭应用后清除')
                        + (this.settings.siteHasAuthCookie(site.origin)
                          ? ' · 检测到认证 Cookie' : ' · 未检测到认证 Cookie')
                    }) {
                      Toggle({ type: ToggleType.Switch, isOn: site.keep })
                        .selectedColor(Palette.brand)
                        .accessibilityText((site.keep ? '关闭 ' : '开启 ') + site.host + ' 保持登录')
                        .onChange((value: boolean): void => {
                          this.settings.setSiteKeep(site.origin, value);
                        })
                    }
                  }, (site: SiteLoginRecord): string => site.origin)
                  Divider().color(Palette.divider).margin({ left: 60 })
                  ListRow({
                    glyph: 'trash',
                    heading: '清除全部网站登录',
                    aux: '清除所有站点的 Cookie 与网页存储，下载任务不受影响',
                    onAction: (): void => { this.settings.clearAllSiteLogins(); }
                  }) {
                    Text('清除')
                      .fontSize(Font.aux)
                      .fontColor(Palette.warning)
                  }
                }.width('100%')
              }
            } else {
              Text('检测到网站登录状态后，会在这里管理保持登录设置。')
                .fontSize(Font.aux)
                .fontColor(Palette.fontSecondary)
                .width('100%')
                .padding({ left: Space.s12, right: Space.s12, bottom: Space.s8 })
            }
          }
          .width('100%').alignItems(HorizontalAlign.Start)
          }

          if (this.category === ROUTE_SETTINGS_EDIT) {
          Column({ space: Space.s8 }) {
            Card({ pad: 0 }) {
              ListRow({
                glyph: 'brush',
                heading: '编辑副本科质',
                // 说明文字跟着档位走；透明源回退 PNG 的规则写在每一档里。
                aux: this.settings.editQualityHint()
              }) {
                SettingSelect({
                  options: EDIT_QUALITIES.selectOptions(),
                  selectedIndex: this.settings.editQualityIndex(),
                  label: this.settings.editQualityLabel(),
                  onPick: (index: number): void => {
                    this.settings.pickEditQuality(index);
                  }
                })
              }
            }
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          }

          if (this.category === ROUTE_SETTINGS_DATA) {
          Column({ space: Space.s8 }) {
            // 写盘失败时这句话顶掉占用说明：状态可能保不住，比「占用多少」重要得多。
            Text(this.settings.saveProblem.length > 0 ? this.settings.saveProblem : this.settings.usedLabel)
              .fontSize(Font.aux).fontColor(Palette.fontSecondary)
            Card({ pad: 0 }) {
              Column() {
                ListRow({
                  glyph: 'trash',
                  heading: '清理临时文件',
                  aux: '打包中断后残留在暂存目录的图片',
                  onAction: (): void => {
                    this.settings.cleanTemp();
                  }
                }) {
                  Text('清理')
                    .fontSize(Font.aux)
                    .fontColor(Palette.brand)
                }

                Divider().color(Palette.divider).margin({ left: 60 })

                ListRow({
                  glyph: 'xCircle',
                  heading: '永久删除全部图片与记录',
                  aux: '连同图库一起清空，不进入最近删除；已导出的副本不受影响',
                  onAction: (): void => {
                    this.settings.confirmClearAll();
                  }
                }) {
                  Text('删除')
                    .fontSize(Font.aux)
                    .fontColor(Palette.warning)
                }
              }
              .width('100%')
            }
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          }

          if (this.category.length === 0) {
          Text(this.appVersionLabel())
            .fontSize(Font.caption)
            .fontColor(Palette.fontTertiary)
            .textAlign(TextAlign.Center)
            .width('100%')
          }
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
        .padding({
          left: ScreenMetrics.sideInset(SCREEN_INSETS.safeLeft),
          right: ScreenMetrics.sideInset(SCREEN_INSETS.safeRight),
          // 根页签与二级页同一种状态栏处理：页面延伸到状态栏下，正文自己让出 safeTop + 标题槽。
          top: ScreenMetrics.topInsetForSettings(SCREEN_INSETS.safeTop),
          bottom: this.category.length === 0 ? SCREEN_INSETS.contentBottomInsetVp + Space.s12
            : SCREEN_INSETS.safeBottom + Space.s12
        })
      }
      .width('100%')
      .height('100%')
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
      .align(Alignment.TopStart)

    }
    .width('100%')
    .height('100%')
  }
}
