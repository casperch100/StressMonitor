# 19 References 與使用限制

查證日期 2026-12-05（Asia/Taipei）。保留原文書目、官方來源與發布的授權條件。各來源按研究或工程目的引用。轉載論文、發行軟體、重用資料及宣稱科學效力，分別有其適用條件。

## 競品

| ID | 公開來源 | 適用與限度 |
|---|---|---|
| REF-W01 | [Welldo 官網](https://www.welldoapp.co/) | 功能與定位。行銷對更新及隱私的說法與支援文件一併判讀。品牌與素材權利保留。 |
| REF-W02 | [Welldo Help Center](https://www.welldoapp.co/support) | 官方方法、頻率、資料不足與 Watch 同步說明入口。公開說法不驗證內部實作。 |
| REF-W03 | [Welldo Privacy Policy](https://www.welldoapp.co/privacy-policy) | 政策列本機健康資料及第三方技術資料。公開政策引用用於研究，未授權複製實作。 |
| REF-W04 | [Welldo 台灣 App Store](https://apps.apple.com/tw/app/welldo-hrv-壓力即時監測-健康習慣-健康/id6756563847) | 免費入口、IAP 與開發者隱私宣告。公開商品名與內容會隨地區及版本變動。 |
| REF-W05 | [Welldo 壓力方法](https://www.welldoapp.co/helparticles/how-welldo-measures-your-stress%3F) · [單次](https://www.welldoapp.co/helparticles/what-is-real-time-stress%3F) · [每日](https://www.welldoapp.co/helparticles/what-is-a-daily-stress-score%3F) | 為競品研究提供 RMSSD、基準及指標區別。公開說明未提供公式、原始程式或可重用的商業授權。 |

## 科學文獻與方法

| ID | 來源 | 適用範圍、授權與限制 |
|---|---|---|
| REF-S01 | Kim et al. (2018). *Stress and Heart Rate Variability: A Meta-Analysis and Review of the Literature*. Psychiatry Investigation 15(3), 235–245. [期刊全文](https://www.psychiatryinvestigation.org/upload/pdf/pi-2017-08-17.pdf) · [PubMed](https://pubmed.ncbi.nlm.nih.gov/29486547/) | 文獻回顧支持 HRV 與壓力情境關聯。CC BY-NC 4.0；商業重製論文內容需權利。研究結果非此 App 的校驗。 |
| REF-S02 | ESC/NASPE Task Force (1996). *Heart Rate Variability: Standards of Measurement, Physiological Interpretation, and Clinical Use*. Circulation 93(5), 1043–1065；European Heart Journal 17(3), 354–381. [OUP 出版頁](https://academic.oup.com/eurheartj/article-abstract/17/3/354/485572) · [ESC 版本](https://www.escardio.org/static-file/Escardio/Guidelines/Scientific-Statements/guidelines-Heart-Rate-Variability-FT-1996.pdf) | HRV 測量定義、短期／長期尺度與資料要求。出版權保留，使用書目與自行表述的概念；公開 PDF 不授權重製。無 Apple Watch 產品閾值。 |
| REF-S03 | Shaffer & Ginsberg (2017). *An Overview of Heart Rate Variability Metrics and Norms*. Frontiers in Public Health 5:258. [期刊全文](https://www.frontiersin.org/journals/public-health/articles/10.3389/fpubh.2017.00258/full) | HRV 指標、超短／短／長時間差異與常模；CC BY，重用須署名及遵守條款。禁止用研究常模當本產品分界。 |
| REF-S04 | Firstbeat Technologies (2014). *Stress and Recovery Analysis Method Based on 24-hour Heart Rate Variability*. [官方說明與白皮書](https://www.firstbeat.com/en/stress-recovery-analysis-method-based-24-hour-heart-rate-variability-firstbeat-white-paper-2/) · [原 PDF](https://www.firstbeat.com/wp-content/uploads/2015/10/Stress-and-recovery_white-paper_20145.pdf) | 商業方法的廠商白皮書。可參考 24 小時與活動區分。未核可模型、程式或授權，無法直接移植至離散 HealthKit 樣本。 |
| REF-S05 | [Kubios HRV Analysis Methods](https://www.kubios.com/blog/hrv-analysis-methods/) | 原廠方法與公式資料、Baevsky SI 變體，引用公開定義。文件公開不授權軟體／服務的商業再利用。 |
| REF-S06 | Baevsky & Chernikova (2017). *Heart Rate Variability Analysis: Physiological Foundations and Main Methods*. Cardiometry 10, 66–76. [DOI](https://doi.org/10.12710/cardiometry.2017.10.6676) · [期刊條目](https://cardiometry.net/rus/issues/no10-may-2017/heart-rate-variability-analysis) | 原作者方法背景與指數脈絡；未核實文章轉載許可，僅引用書目與方法。 |
| REF-S07 | Huizinga et al. (2025). *Determining Autonomic Sympathetic Tone and Reactivity Using Baevsky’s Stress Index*. [期刊論文](https://journals.physiology.org/doi/10.1152/ajpregu.00243.2024) | 自律調節情境的研究對照，適用範圍限其設計。未取得正文重製權。 |
| REF-S08 | Laborde, Mosley & Thayer (2017). *Heart Rate Variability and Cardiac Vagal Tone in Psychophysiological Research*. [期刊全文](https://doi.org/10.3389/fpsyg.2017.00213) | 實驗規劃、姿勢／呼吸／短期窗與資料報告；CC BY，署名重用。 |
| REF-S09 | Hernando et al. (2018). *Validation of the Apple Watch for Heart Rate Variability Measurements during Relax and Mental Stress in Healthy Subjects*. [期刊全文](https://doi.org/10.3390/s18082619) | 特定年代手錶、受試者與受控情境的穿戴 RR／HRV 對照，CC BY。不可推論本專案支援裝置、資料量或效力。 |

## Apple 平台

Apple 文件用於查 API 行為、配置與適用條款。Apple SDK、帳號、簽署、資料及 App Store 發布受適用協議與商店規範約束，公開文件非獨立的程式轉載授權。發行前重查。

| ID | 官方來源 | 查證範圍 |
|---|---|---|
| REF-A01 | [HealthKit](https://developer.apple.com/documentation/healthkit) | 平台入口與 SDK 範圍。 |
| REF-A02 | [Setting up HealthKit](https://developer.apple.com/documentation/healthkit/setting-up-healthkit) · [Configuring HealthKit Access](https://developer.apple.com/documentation/xcode/configuring-healthkit-access) | Capability、用途說明與平台配置。 |
| REF-A03 | [Authorizing Access to Health Data](https://developer.apple.com/documentation/healthkit/authorizing-access-to-health-data) · [Protecting User Privacy](https://developer.apple.com/documentation/healthkit/protecting-user-privacy) | 授權流程與 read-denied 可觀測性限制。 |
| REF-A04 | [SDNN](https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/heartratevariabilitysdnn) · [HR](https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/heartrate) · [RHR](https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/restingheartrate) | 量測語意、單位與來源。 |
| REF-A05 | [Heartbeat Series Sample](https://developer.apple.com/documentation/healthkit/hkheartbeatseriessample) · [Heartbeat Series Query](https://developer.apple.com/documentation/healthkit/hkheartbeatseriesquery) · [precededByGap](https://developer.apple.com/documentation/healthkit/hkheartbeatseriesquerydescriptor/heartbeat/precededbygap) | 存取介面、offset 與 gap。對可讀密度及 NN 級資訊須實測。 |
| REF-A06 | [HR Motion Context](https://developer.apple.com/documentation/healthkit/hkmetadatakeyheartratemotioncontext) · [Apple Watch 心率記錄說明](https://support.apple.com/en-us/120277) | 心率情境以及動態記錄間隔。 |
| REF-A07 | [Developer Account Overview](https://developer.apple.com/help/account/basics/about-your-developer-account) · [iOS Supported Capabilities](https://developer.apple.com/help/account/reference/supported-capabilities-ios/) | Personal Team、ADP、ADEP 與能力表，真機簽署待確認。 |
| REF-A08 | [App Review Guidelines `5.1.3](https://developer.apple.com/app-store/review/guidelines/#health-and-health-research) · [Health & Fitness](https://developer.apple.com/health-fitness/) | HealthKit、健康資料與 iCloud、App Store 申報；新研究用途另評估。 |
| REF-A09 | [Executing Observer Queries](https://developer.apple.com/documentation/healthkit/executing-observer-queries) · [Anchored Object Query](https://developer.apple.com/documentation/healthkit/hkanchoredobjectquery) | 背景及增量機制。可用時機與資料抵達需真機取證。 |
| REF-A10 | [SwiftData](https://developer.apple.com/documentation/swiftdata) · [Protecting the User’s Data](https://developer.apple.com/documentation/uikit/protecting-the-user-s-privacy) | 儲存框架與保護設計候選。交易、排除備份等由 Spike 驗證。 |
| REF-A11 | [Apple Watch Series 12 與新感測系統](https://www.apple.com/newsroom/2026/09/introducing-apple-watch-series-12-with-the-all-new-health-sensing-system/) | 裝置世代與 Recovery HRV 的公開資訊。無法據此證明 App 有固定採樣流。 |

## 實作參考

| ID | 來源 | 授權與適用範圍 |
|---|---|---|
| REF-I01 | [NeuroKit2 GitHub](https://github.com/neuropsychology/NeuroKit) · [MIT LICENSE](https://github.com/neuropsychology/NeuroKit/blob/master/LICENSE) · [官方 HRV 範例](https://neuropsychology.github.io/NeuroKit/examples/ecg_hrv/ecg_hrv.html) | 可作 Python 計算對照。MIT 可商用，散布時依條款保留著作權及許可聲明。套件依賴、資料及文件中的第三方內容各自檢視；鎖定版本與 preprocessing 政策。 |
| REF-I02 | [Apple Developer Program License Agreement](https://developer.apple.com/support/terms/) | 核對 Apple SDK 與 HealthKit 適用版本及資料處理條款；App 上線前重查。 |

## 資料集

| ID | 來源 | 授權與適用範圍 |
|---|---|---|
| REF-D01 | [WESAD 作者頁](https://ubi29.informatik.uni-siegen.de/usi/data_wesad.html) | 僅科學、非商業用途，出版須署名；產品商用需釐清或另獲權利。 |
| REF-D02 | [UCI WESAD 索引](https://archive.ics.uci.edu/dataset/465/wesad) | 外部索引與書目，15 位實驗室參與者。資料使用依原作者條件。 |
| REF-D03 | Schmidt et al. (2018). *Introducing WESAD, a Multimodal Dataset for Wearable Stress and Affect Detection*. [作者論文](https://www.eti.uni-siegen.de/ubicomp/papers/ubi_icmi2018.pdf) · [ACM DOI](https://doi.org/10.1145/3242969.3242985) | 原實驗條件、感測器、頻率與標籤定義。人體資料授權依 REF-D01，論文重製另依出版條款。 |

## 建模

- REF-M01　The Open Group *ArchiMate 3.2 Reference Cards* 與 Archi 的 3.2 關聯矩陣提供語意對照。採用自有模型；規範與矩陣維持各自權利。[The Open Group 參考卡](https://www.opengroup.org.cn/sites/default/files/N221C_%E6%97%A0%E6%B0%B4%E5%8D%B0%E7%89%88.pdf) · [Archi 關聯矩陣](https://github.com/archimatetool/archi/blob/master/com.archimatetool.model/model/relationships.xml)
- REF-M02　The Open Group 的 Model Exchange 3.1 XSD 由 Archi Repository 提供。此專案交付原創模型；XSD 只做本機驗證，獨立適用其授權。[Model XSD](https://github.com/archimatetool/archi/blob/master/org.opengroup.archimate.xmlexchange/xsd/archimate3_Model.xsd) · [Archi 使用手冊](https://www.archimatetool.com/downloads/archi/Archi%20User%20Guide.pdf)
