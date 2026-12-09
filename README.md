# 圈个日子

圈个日子是一款本机保存的中文倒数日应用，支持 iOS、Android、macOS 和 Windows。第一次打开就能看到今年还剩多少天。添加自己的日期后，可以把最关心的日子设为主卡，也可以把接下来几件事一起放在主屏上。

[设计、竞品调研与实施计划](docs/plans/2026-12-07-release.md) · [多日组件设计与验收](docs/plans/2026-12-07-widget-agenda.md)

## 界面预览

| 手机首页 | 深色模式 | 清单预览 |
| --- | --- | --- |
| ![圈个日子首页，距离小满的到来还有 8 周 1 天](docs/previews/phone.png) | ![同一张预产期主卡和日期清单的深色界面](docs/previews/dark.png) | ![中号清单预览，三个日子各自显示倒计时](docs/previews/widget-preview-agenda.png) |

![桌面左侧是预产期主卡与日期清单，右侧是农历生日的下一次日期和年龄](docs/previews/desktop.png)

以上界面取自本地 Web 构建，示例日期为 2026 年 12 月 8 日。首次打开应用时显示年度主卡。[年度进度](docs/previews/year.png) · [添加与编辑](docs/previews/editor.png) · [农历日期选择](docs/previews/lunar-picker.png) · [小组件预览](docs/previews/widget-preview.png)

[iPhone 15 Pro Max 真机首页](docs/previews/iphone-device-home.png) · [iPhone 模拟器首页](docs/previews/ios.png) · [iPhone 主卡与三项清单](docs/previews/ios-widget-agenda.png) · [iPhone 三项与六项清单对照](docs/previews/ios-widget-agenda-large.png) · [Android 主屏主卡](docs/previews/android-widget.png) · [Android 六项清单](docs/previews/android-widget-agenda.png)

[小组件背景选择](docs/previews/widget-background-picker.png) · [iPhone 月夜主卡和清单](docs/previews/ios-widget-background.png) · [Android 雾山主卡](docs/previews/android-widget-background.png)

[iPhone 小号四行清单，不再重复显示“前／后”](docs/previews/ios-widget-agenda-small.png) · [小号长读数与大字号对照](docs/previews/ios-widget-agenda-small-type.png) · [中号清单的两行布局](docs/previews/ios-widget-agenda-medium.png) · [自选日子与主卡](docs/previews/ios-widget-selected-days.png)

## 使用

1. 点「添加」，填写名字和日期。日期右侧可切换公历和农历，切换时保留同一天。三种重复方式都支持两种历法。点农历日期可弹出日历，选择年份、月份和日子，并核对对应的公历日期。按年重复只需选起始日期，已有生日和纪念日会保留年龄或周年读数。
2. 第一个日子会成为首页主卡。点开其他日子可选「设为主卡」，也可以在详情里恢复年度主卡。在详情里点「日子封面」或右上角壁纸按钮可为这个日子单独选图，详情页背景和卡片会一起使用这张图；选回「跟随页面」，则回退到全局详情背景，首页主卡回退到主界面背景。
3. iPhone、Android 和 Mac 在组件库搜索「圈个日子」。「主卡」显示一个大数字，「清单」显示多个日子，年度进度也会作为清单中的一项显示。iOS 17 起长按主屏组件，macOS 14 起右键点组件，选「编辑小组件」即可指定主卡的一个日子，或勾选清单里的多个日子。每个组件独立保存选择。清空选择后，主卡重新跟随首页，清单从全部日子中自动排列。苹果小号紧凑清单最多选 4 项，中号详单 3 项，大号详单 6 项。字号放大时，清单会减少同屏行数。
4. 清单先列今天和未来的日子，再从近到远列出过去的日子。小号直接显示名称、数值与单位，不再在读数后重复「前／后」。中、大号多一行日期，放不下时在页脚显示「另 N 项」。当天直接显示「今天」，每年重复的生日和纪念日显示下一次。点清单里的某一行会直接打开这个日子的详情；点主卡会打开主卡对应的日子。[四行清单的设计与验收](docs/plans/2026-12-08-small-agenda-widget.md)
5. 首页右上角的壁纸按钮可以设置「主界面背景」，首次使用默认为「月夜」。详情页和小组件默认跟随主界面。每个日子可在详情右上角单独设置背景；没有单独设置时，详情页回退到全局详情背景。全局详情背景可在年度进度详情右上角设置，选择内置风景、纸色或自己的照片。要单独换某个小组件的图，在桌面上编辑那一个组件，打开「背景」。两处都可以选回「跟随主界面」。
6. Windows 在详情中点「小窗背景」选图，点「打开置顶小窗」查看。切换到清单后点「编辑」即可勾选日子，点「恢复全部」回到自动清单。选择保存在这台电脑上，首页的主卡可另外指定。
7. 点首页右上角的调节图标打开「默认倒计时格式」，可选「自动」「天数」「周和天」或「月和天」。在添加或编辑日子时，点日期下方的「倒计时格式」即可单独设置，预览会立即更新。选回「跟随默认」后，这个日子会随全局设置变化。内置年度卡可在详情里点「年度进度格式」单独设置。年度进度详情提供「删除年度进度」，删除后首页和系统小组件都不再显示。

| 日期 | 如何显示 |
| --- | --- |
| 年度进度 | 数到当年 12 月 31 日，不含今天。分月刻度和百分比按今年总天数计算 |
| 一次性日期 | 未来显示剩余天数，当天显示「今天」，之后显示「已过」 |
| 按月重复 | 从起始日期开始，到当天显示「今天」。当月没有对应日期时按月末计算，下个月仍按原始日号计算。按农历重复时，闰月也算一个月 |
| 已有预产期 | 使用「自动」时，剩余至少七天按周和天显示，例如 58 天为「8 周 2 天」。不足一周按天显示 |
| 按年重复 | 到当天仍显示本次，次日自动指向下一次。旧版保存的生日和纪念日仍显示年龄或周年数 |
| 公历、农历规则 | 2 月 29 日在平年按 2 月 28 日。没有同名闰月时回落普通月，农历三十遇小月取廿九 |

Android 清单可拖动边缘调整尺寸。缩成小方块时最多显示 4 个日子，拉大后可显示日期和最多 6 项。在支持的桌面长按组件，点编辑或设置图标可更改这一份清单的日子。没有编辑入口的桌面可移除组件后重新添加，应用中的记录会保留。

iPhone 上若要给某个小组件单独使用照片，在「编辑小组件」里将背景设为「自选照片」，再点照片栏选择图像文件。如果图片只在相册里，可以先通过分享菜单存入「文件」。

「月和天」按完整的公历月计算。比如平年 1 月 31 日到 2 月 28 日显示「1 个月」，到 3 月 30 日显示「1 个月 30 天」。剩余天数不足整月时只显示天数。每个日子的格式也用于主卡、桌面小组件和 Windows 置顶小窗，同一份清单中可以同时出现不同单位。[格式设计与验收](docs/plans/2026-12-07-countdown-format.md)

## 本机数据

各设备独立保存自己的事件，离线可用。事件列表和主卡 ID 一起写入应用本地首选项 `nice_day_state_v1`。Apple 和 Android 的组件使用一份本机快照，记录主卡、各日子的名称、计数类型和日期。组件按设备当日排序和补位。农历按月或按年重复的日子会本地换算接下来 32 次日期，并保留最近两天内的发生日，供跨时区后回到前一天时使用。一次性农历日子只换算一个日期。旧版本升级后，打开一次应用即可更新完整清单。Windows 小窗直接读取应用中的日子。

四款内置风景都随安装包提供。竖屏页面使用竖版构图，横屏和小组件使用横版构图，图片按显示区域等比铺满。页面文字和遮罩会随背景明暗调整，选择「纸色」可恢复随系统明暗切换的纸张外观。升级时，旧版已选的小组件背景会成为主界面背景，让原有组件继续显示同一张图。[小组件背景设计与验收](docs/plans/2026-12-07-widget-backgrounds.md)

iPhone 或 Mac 主屏选用系统的统一着色或透明外观时，系统可以用主题材质替换组件背景。想看照片原色时请使用全彩外观。[Apple 小组件外观说明](https://developer.apple.com/documentation/widgetkit/optimizing-your-widget-for-accented-rendering-mode-and-liquid-glass)

## 运行与验收

项目使用 Flutter 3.50.1、Dart 3.14。先执行 `flutter pub get` 获取开发依赖，然后在对应的开发主机运行下列命令。

| 目标 | 运行 | 构建 |
| --- | --- | --- |
| iOS | 在 Mac 启动 iOS 模拟器，`flutter run -d <模拟器ID>` | `flutter build ios --simulator` |
| Android | 启动 Android 模拟器或连接手机，`flutter run -d <设备ID>` | `flutter build apk --release` |
| macOS | `flutter run -d macos` | `flutter build macos --release` |
| Windows | `flutter run -d windows` | 在安装 Visual Studio C++ 桌面工具的 Windows 上执行 `flutter build windows --release` |
| 本地浏览器预览 | `flutter run -d chrome --no-web-resources-cdn` | `flutter build web --release --no-web-resources-cdn` |

`flutter devices` 会列出可用的设备 ID。应用本身离线使用，首次配置构建工具和获取依赖需要网络。macOS 的 Debug 和 Profile 构建为 Flutter 调试器启用本地连接，Release 包使用沙盒、本机组件共享容器和用户选中文件的只读权限。Web 是额外的本地设计预览，浏览器从同一来源加载渲染器与中文字体，数据保存在该浏览器的当前站点。

```sh
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```

`lib/domain` 处理日期和年重复，`lib/data` 处理本地保存，`lib/ui` 包含首页、编辑、详情与窄屏布局。`lib/platform` 生成系统组件所需的数据。`apple/Shared` 在 iOS 与 macOS 间复用 WidgetKit 代码，`android/app/src/main` 提供桌面组件，`windows/runner` 负责置顶和窗口还原。系统决定原生组件实际刷新的时机。

随包的 Fraunces 与网页预览的 Noto Sans SC 使用 SIL Open Font License。[Fraunces 许可](assets/fonts/OFL.txt) · [Noto Sans SC 许可](web/assets/offline_fonts/OFL.txt)
