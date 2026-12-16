import Foundation

/// App strings in Chinese, English and Arabic. Views read them through `AppSettings.text(_:)` so
/// they redraw when the language changes; services (which have no view) use `L10n` directly.
enum L10n {
    static let languageKey = "app-language"

    /// The chosen language, or the device's language the first time the app runs.
    static var language: AppSettings.Language {
        if let raw = UserDefaults.standard.string(forKey: languageKey), let saved = AppSettings.Language(rawValue: raw) {
            return saved
        }
        return systemLanguage
    }

    static var systemLanguage: AppSettings.Language {
        let preferred = (Locale.preferredLanguages.first ?? "en").lowercased()
        if preferred.hasPrefix("zh") { return .chinese }
        if preferred.hasPrefix("ar") { return .arabic }
        return .english
    }

    static func text(_ key: String, _ language: AppSettings.Language = L10n.language) -> String {
        guard let value = table[key] else { return key }
        switch language {
        case .chinese: return value.zh
        case .english: return value.en
        case .arabic: return value.ar
        }
    }

    /// `text(key)` used as a `String(format:)` template (%@, %d, positional %1$@ …).
    static func format(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: text(key), arguments: arguments)
    }

    typealias Entry = (zh: String, en: String, ar: String)

    private static let table: [String: Entry] = general
        .merging(library) { $1 }
        .merging(legal) { $1 }
        .merging(plaza) { $1 }
        .merging(moderation) { $1 }
        .merging(recognition) { $1 }

    // MARK: General

    private static let general: [String: Entry] = [
        "home": ("首页", "Home", "الرئيسية"),
        "plaza": ("广场", "Plaza", "الساحة"),
        "library": ("资料库", "Library", "المكتبة"),
        "settings": ("设置", "Setting", "الإعدادات"),
        "search": ("搜索歌曲、艺人、歌单", "Search songs, artists, playlists", "ابحث عن أغانٍ وفنانين وقوائم"),
        "language": ("语言", "Language", "اللغة"),
        "notifications": ("通知", "Notifications", "الإشعارات"),
        "about": ("关于", "About", "حول"),
        "version": ("版本", "Version", "الإصدار"),
        "policy": ("隐私政策", "Privacy Policy", "سياسة الخصوصية"),
        "termsOfService": ("服务条款", "Terms of Service", "شروط الخدمة"),
        "support": ("支持", "Support", "الدعم"),
        "import": ("导入本地音乐", "Import Local Music", "استيراد موسيقى محلية"),
        "cancel": ("取消", "Cancel", "إلغاء"),
        "create": ("创建", "Create", "إنشاء"),
        "done": ("完成", "Done", "تم"),
        "ok": ("好", "OK", "حسنًا"),
        "save": ("保存", "Save", "حفظ"),
        "delete": ("删除", "Delete", "حذف"),
        "details": ("详情", "Details", "التفاصيل"),
        "rename": ("修改名称", "Rename", "إعادة التسمية"),
        "noResults": ("没有搜索结果", "No Results", "لا توجد نتائج"),
        "importing": ("正在导入媒体…", "Importing media…", "جارٍ استيراد الوسائط…"),
        "importFailed": ("导入失败", "Import Failed", "فشل الاستيراد"),
        "importComplete": ("导入完成", "Import Complete", "اكتمل الاستيراد"),
        "itemsImported": ("个本地媒体文件已加入资料库。", "local media items were added to your library.", "عنصر وسائط محلي أُضيف إلى مكتبتك."),
        "emailFeedback": ("邮件反馈", "Email Feedback", "ملاحظات عبر البريد"),
        "feedbackSubject": ("意见反馈", "Feedback", "ملاحظات"),
        "feedbackContent": ("内容", "Message", "الرسالة"),
        "sendEmail": ("打开邮件", "Open Mail", "فتح البريد"),
        "mailUnavailable": ("无法启动邮件应用，请确认设备已安装邮件客户端。", "Unable to open a mail app. Make sure an email client is installed.", "تعذّر فتح تطبيق البريد. تأكد من تثبيت تطبيق بريد."),
        "notificationDenied": ("通知权限已在系统中关闭，请前往系统设置开启。", "Notifications are disabled in system settings. Open Settings to enable them.", "الإشعارات معطّلة في إعدادات النظام. افتح الإعدادات لتفعيلها."),
        "openSettings": ("打开设置", "Open Settings", "فتح الإعدادات"),
    ]

    // MARK: Library and playback

    private static let library: [String: Entry] = [
        "songs": ("音乐库", "Songs", "الأغاني"),
        "artists": ("艺人", "Artists", "الفنانون"),
        "librarySongs": ("歌曲", "Songs", "الأغاني"),
        "playlists": ("歌单", "Playlists", "قوائم التشغيل"),
        "recent": ("最近播放", "Recently Played", "المُشغَّلة مؤخرًا"),
        "top": ("播放排行", "Top Played", "الأكثر تشغيلًا"),
        "allSongs": ("全部歌曲", "All Songs", "كل الأغاني"),
        "newPlaylist": ("新建歌单", "New Playlist", "قائمة تشغيل جديدة"),
        "playlistName": ("歌单名称", "Playlist Name", "اسم القائمة"),
        "tracks": ("首歌曲", "tracks", "أغنية"),
        "songsSection": ("歌曲", "Songs", "الأغاني"),
        "videos": ("视频", "Videos", "الفيديوهات"),
        "video": ("视频", "Video", "فيديو"),
        "noVideos": ("暂无本地视频", "No local videos", "لا توجد فيديوهات محلية"),
        "noMusic": ("暂无本地音乐", "No Local Music", "لا توجد موسيقى محلية"),
        "importHint": ("本应用只支持本地音乐播放，需要从“文件”导入音乐或视频", "This app only plays local media. Import music or video from Files.", "يشغّل هذا التطبيق الوسائط المحلية فقط. استورد الموسيقى أو الفيديو من تطبيق الملفات."),
        "addPlaylist": ("添加到歌单", "Add to Playlist", "إضافة إلى قائمة"),
        "removePlaylist": ("从歌单移除", "Remove from Playlist", "إزالة من القائمة"),
        "noPlaylists": ("暂无歌单", "No Playlists", "لا توجد قوائم تشغيل"),
        "sortBy": ("排序方式", "Sort By", "ترتيب حسب"),
        "sortTitle": ("标题", "Title", "العنوان"),
        "sortArtist": ("艺人", "Artist", "الفنان"),
        "sortNewestAdded": ("最新添加", "Newest Added", "الأحدث إضافة"),
        "sortRecentlyPlayed": ("最新播放", "Recently Played", "المُشغَّلة مؤخرًا"),
        "sortMostPlayed": ("播放次数", "Play Count", "عدد مرات التشغيل"),
        "plays": ("次播放", "plays", "تشغيل"),
        "nowPlaying": ("正在播放", "Now Playing", "قيد التشغيل"),
        "playAll": ("播放全部", "Play All", "تشغيل الكل"),
        "shufflePlay": ("随机播放", "Shuffle Play", "تشغيل عشوائي"),
        "deletePlaylist": ("删除歌单", "Delete Playlist", "حذف القائمة"),
        "musicVideos": ("音乐视频", "Music Videos", "فيديوهات موسيقية"),
        "unknownArtist": ("未知艺人", "Unknown Artist", "فنان غير معروف"),
        "changeCover": ("上传封面", "Upload Cover", "رفع غلاف"),
        "addSongs": ("添加音乐", "Add Songs", "إضافة أغانٍ"),
        "manageSongs": ("管理音乐", "Manage Songs", "إدارة الأغاني"),
        "album": ("专辑", "Album", "الألبوم"),
        "duration": ("时长", "Duration", "المدة"),
        "file": ("本地文件", "Local File", "ملف محلي"),
        "added": ("已添加", "Added", "تمت الإضافة"),
        "playNext": ("下一首播放", "Play Next", "تشغيل التالي"),
        "songName": ("歌曲名称", "Song Name", "اسم الأغنية"),
        "lyrics": ("歌词", "Lyrics", "الكلمات"),
        "noLyrics": ("暂无歌词", "No Lyrics", "لا توجد كلمات"),
        "uploadLyrics": ("上传歌词", "Upload Lyrics", "رفع الكلمات"),
        "deleteSongTitle": ("如何删除这首歌曲？", "How would you like to remove this song?", "كيف تريد إزالة هذه الأغنية؟"),
        "removeFromLibrary": ("仅从音乐库移除", "Remove from Library Only", "إزالة من المكتبة فقط"),
        "deleteLocalFile": ("删除本地文件", "Delete Local File", "حذف الملف المحلي"),
        "deleteLocalMessage": ("删除本地文件后无法恢复；仅从音乐库移除会保留设备中的文件。", "Deleting the local file cannot be undone. Removing it from the library keeps the file on this device.", "لا يمكن التراجع عن حذف الملف المحلي. أما الإزالة من المكتبة فتُبقي الملف على هذا الجهاز."),
        "deletePlaylistTitle": ("删除歌单", "Delete Playlist", "حذف القائمة"),
        "playlistOnly": ("删除歌单，保留音乐", "Delete Playlist, Keep Music", "حذف القائمة مع الإبقاء على الموسيقى"),
        "playlistAndFiles": ("删除歌单及本地音乐", "Delete Playlist and Local Music", "حذف القائمة والموسيقى المحلية"),
        "deletePlaylistMessage": ("保留音乐不会删除歌曲或本地文件；删除本地音乐无法恢复，这些歌曲也会从音乐库及其他歌单中移除。", "Keeping music leaves songs and local files unchanged. Deleting local music cannot be undone and also removes these songs from the library and other playlists.", "الإبقاء على الموسيقى لا يغيّر الأغاني أو الملفات المحلية. أما حذف الموسيقى المحلية فلا يمكن التراجع عنه ويزيل هذه الأغاني من المكتبة والقوائم الأخرى."),
        "renamePlaylist": ("修改歌单名称", "Rename Playlist", "إعادة تسمية القائمة"),
        "editSongInfo": ("修改歌曲信息", "Edit Song Info", "تعديل معلومات الأغنية"),
        "artistName": ("艺人名称", "Artist Name", "اسم الفنان"),
        "songTab": ("歌曲", "Songs", "الأغاني"),
        "videoTab": ("视频", "Videos", "الفيديوهات"),
        "editVideoInfo": ("修改视频信息", "Edit Video Info", "تعديل معلومات الفيديو"),
        "videoName": ("视频名称", "Video Name", "اسم الفيديو"),
        "deleteVideoTitle": ("如何删除这个视频？", "How would you like to remove this video?", "كيف تريد إزالة هذا الفيديو؟"),
    ]

    // MARK: Recognition

    private static let recognition: [String: Entry] = [
        "recognizeMusic": ("听歌识曲", "Recognize Music", "التعرّف على الموسيقى"),
        "recognizing": ("正在聆听…", "Listening…", "جارٍ الاستماع…"),
        "recognizeHint": ("点击开始识别后，应用使用麦克风生成声音特征并交给 Apple ShazamKit 识别歌曲，不保存录音。", "When you start recognition, the app uses your microphone to create an audio signature for Apple ShazamKit to identify the song. The app does not save recordings.", "عند بدء التعرّف، يستخدم التطبيق الميكروفون لإنشاء بصمة صوتية لتحديد الأغنية عبر Apple ShazamKit. لا يحفظ التطبيق التسجيلات."),
        "startRecognizing": ("开始识别", "Start Listening", "ابدأ الاستماع"),
        "stopRecognizing": ("停止识别", "Stop Listening", "إيقاف الاستماع"),
        "noRecognition": ("暂未识别到歌曲，请重试", "No song identified yet. Try again.", "لم يتم التعرّف على أي أغنية بعد. حاول مرة أخرى."),
        "microphoneDenied": ("需要麦克风权限才能听歌识曲", "Microphone access is required to recognize music", "يلزم الوصول إلى الميكروفون للتعرّف على الموسيقى"),
        "recognitionResultUnavailable": ("暂时无法显示识曲结果，请稍后重试。", "This result is unavailable. Please try again later.", "نتيجة التعرّف غير متاحة حاليًا. حاول مرة أخرى لاحقًا."),
        "recognitionFailed": ("无法录制麦克风声音。", "Unable to record microphone audio.", "تعذّر تسجيل صوت الميكروفون."),
        "recognitionServiceDown": ("识曲服务暂时不可用，请稍后再试。", "The recognition service is unavailable. Try again later.", "خدمة التعرّف غير متاحة. حاول لاحقًا."),
        "openAppleMusic": ("在 Apple Music 中打开", "Open in Apple Music", "فتح في Apple Music"),
    ]

    // MARK: Plaza

    private static let plaza: [String: Entry] = [
        "pz.connecting": ("连线中", "Connecting", "جارٍ الاتصال"),
        "pz.online": ("在线", "Online", "متصل"),
        "pz.offline": ("离线", "Offline", "غير متصل"),
        "pz.searchPlaceholder": ("搜索歌曲、艺人、用户或地区…", "Search songs, artists, people or places…", "ابحث عن أغنية أو فنان أو شخص أو مكان…"),
        "pz.nobodyOnline": ("暂时没有人在线", "Nobody is online right now", "لا يوجد أحد متصل الآن"),
        "pz.zoom": ("缩放地球", "Zoom the globe", "تكبير الكرة الأرضية"),
        "pz.selectedPlace": ("所选地点", "Selected place", "المكان المحدد"),
        "pz.peopleCount": ("%d人", "%d people", "%d أشخاص"),
        "pz.clearPlace": ("取消选择地点", "Clear place", "إلغاء تحديد المكان"),
        "pz.all": ("全部", "All", "الكل"),
        "pz.onlineUsers": ("在线用户", "Online", "المتصلون"),
        "pz.noShares": ("暂时没有人公开听歌状态", "No one is sharing on the Plaza yet", "لا أحد يشارك في الساحة بعد"),
        "pz.noMatch": ("没有匹配的用户", "No matching people", "لا يوجد أشخاص مطابقون"),
        "pz.shuffle": ("随机", "Shuffle", "عشوائي"),
        "pz.shuffleHint": ("随机显示另外 %d 位用户", "Show %d other people at random", "عرض %d أشخاص آخرين عشوائيًا"),
        "pz.history": ("接收记录", "Received", "المستلمة"),
        "pz.clearHistory": ("清除记录", "Clear", "مسح"),
        "pz.noHistory": ("还没有接收过文件", "Nothing received yet", "لم تستلم أي ملف بعد"),
        "pz.fromLine": ("来自 %@ · %@ · %@", "From %@ · %@ · %@", "من %@ · %@ · %@"),
        "pz.anonymous": ("匿名访客", "Anonymous", "زائر مجهول"),
        "pz.fileRemoved": ("文件已移除", "File removed", "أُزيل الملف"),
        "pz.imported": ("已导入", "Imported", "مستورد"),
        "pz.import": ("导入", "Import", "استيراد"),
        "pz.retry": ("重试", "Retry", "إعادة المحاولة"),
        "pz.clearPartial": ("清除断点", "Clear Partial", "مسح الجزء المنزّل"),
        "pz.song": ("歌曲", "Song", "أغنية"),
        "pz.download": ("下载", "Download", "تنزيل"),
        "pz.downloadConfirm": ("是否接收来自「%1$@」的文件「%2$@」（%3$@）？", "Receive “%2$@” (%3$@) from %1$@?", "هل تريد استلام «%2$@» (%3$@) من %1$@؟"),
        "pz.unknownRegion": ("地区未知", "Unknown place", "مكان غير معروف"),
        "pz.unavailable": ("不可传输", "Unavailable", "غير متاح"),
        "pz.listen": ("听听看", "Listen", "استمع"),
        "pz.pausePreview": ("暂停试听", "Pause preview", "إيقاف المعاينة مؤقتًا"),
        "pz.resumePreview": ("继续试听", "Resume preview", "متابعة المعاينة"),
        "pz.profileTitle": ("广场资料", "Plaza Profile", "ملفك في الساحة"),
        "pz.nickname": ("昵称", "Nickname", "الاسم المستعار"),
        "pz.chooseAvatar": ("选择头像", "Choose Avatar", "اختيار صورة رمزية"),
        "pz.removeAvatar": ("移除头像", "Remove Avatar", "إزالة الصورة الرمزية"),
        "pz.avatarLoadFailed": ("无法加载头像：%@", "Couldn’t load the avatar: %@", "تعذّر تحميل الصورة الرمزية: %@"),
        "pz.shareToggle": ("公开正在听", "Show what I’m playing", "إظهار ما أستمع إليه"),
        "pz.shareFooter": ("开启后，其他用户可以看到你的昵称、头像、城市、歌名、艺人和播放状态。广场不会传输歌曲文件。", "Others can see your nickname, avatar, city, song title, artist and playback status when enabled. Plaza does not transfer song files.", "عند التفعيل يرى الآخرون اسمك المستعار وصورتك ومدينتك وعنوان الأغنية والفنان وحالة التشغيل. لا تُنقل ملفات الأغاني."),
        "pz.calloutGroup": ("%@ 等%d人", "%@ · %d people", "%@ · %d أشخاص"),
        "pz.sharedFile": ("分享：%@", "Shared: %@", "مشاركة: %@"),
        "pz.guest": ("游客", "Guest", "ضيف"),
        "pz.completed": ("已完成", "Done", "اكتمل"),
        "pz.findProvider": ("查找提供者", "Finding sources", "البحث عن مصادر"),
        "pz.err.historySave": ("记录无法保存：%@", "Couldn’t save the history: %@", "تعذّر حفظ السجل: %@"),
        "pz.err.historyRead": ("接收记录无法读取：%@", "Couldn’t read the received list: %@", "تعذّرت قراءة قائمة المستلمات: %@"),
        "pz.err.identity": ("无法读取广场身份：%@", "Couldn’t load your Plaza identity: %@", "تعذّر تحميل هويتك في الساحة: %@"),
        "pz.err.heartbeat": ("心跳失败", "Heartbeat failed", "فشل نبض الاتصال"),
        "pz.err.handshake": ("节点 15 秒内未完成握手", "The node didn’t finish the handshake within 15 s", "لم يكمل الخادم المصافحة خلال 15 ثانية"),
        "pz.err.signLogin": ("无法签名登录：%@", "Couldn’t sign in to the node: %@", "تعذّر تسجيل الدخول إلى الخادم: %@"),
        "pz.err.identityMismatch": ("节点返回的身份与本机不一致。", "The node returned a different identity than this device’s.", "أعاد الخادم هوية مختلفة عن هوية هذا الجهاز."),
        "pz.err.clock": ("广场发布被节点拒绝：本机时间与节点相差过大，请开启自动设置时间。", "The node refused your Plaza update: this device’s clock is too far off. Turn on Set Automatically for date and time.", "رفض الخادم تحديثك في الساحة: ساعة الجهاز غير دقيقة. فعّل الضبط التلقائي للتاريخ والوقت."),
        "pz.err.rejected": ("广场发布被节点拒绝：%@", "The node refused your Plaza update: %@", "رفض الخادم تحديثك في الساحة: %@"),
        "pz.err.blocked": ("你的广场资料因被多次举报或违反社区规则，暂时不会在广场显示。", "Your Plaza profile is hidden for now because it was reported several times or broke the community rules.", "ملفك في الساحة مخفي حاليًا لأنه أُبلغ عنه عدة مرات أو خالف قواعد المجتمع."),
        "pz.err.nameBlocked": ("昵称包含不允许的内容，请修改后再试。", "Your nickname contains words that aren’t allowed. Please change it.", "يحتوي اسمك المستعار على كلمات غير مسموح بها. يُرجى تغييره."),
        "pz.err.disconnected": ("与节点的连接已断开", "Disconnected from the node", "انقطع الاتصال بالخادم"),
        "pz.err.sendFailed": ("发送失败", "Send failed", "فشل الإرسال"),
        "pz.err.dhtTimeout": ("DHT 查询超时", "DHT lookup timed out", "انتهت مهلة البحث في DHT"),
        "pz.err.nicknameLength": ("昵称需为 1 至 40 个字符。", "Nicknames must be 1–40 characters.", "يجب أن يتكون الاسم المستعار من 1 إلى 40 حرفًا."),
        "pz.submitAvatar": ("保存并送审", "Save & Submit", "حفظ وإرسال"),
        "pz.reviewNotice": ("保存并送审会将头像缩略图和广场身份发给审核人员，即使分享已关闭。审核通过并开启分享后才会公开。", "Save & Submit sends your thumbnail and Plaza ID for human review even if sharing is off. Only approved photos are shown when sharing is on.", "يرسل الحفظ والإرسال صورة مصغّرة ومعرّف الساحة للمراجعة البشرية حتى عند إيقاف المشاركة. لا تظهر الصورة إلا بعد الموافقة وتفعيل المشاركة."),
        "pz.notPublic": ("头像尚未获准公开或审核服务不可用。其他听众将看到昵称首字。", "This photo is not approved or review is unavailable. Others see your initial.", "لم تُعتمد الصورة أو خدمة المراجعة غير متاحة. يظهر للآخرين الحرف الأول من اسمك."),
        "pz.reviewFailed": ("未能送审。请检查网络，或等上一张头像审核完成后再试。", "Could not submit. Check your connection or wait for your previous review to finish.", "تعذّر الإرسال. تحقّق من الاتصال أو انتظر انتهاء مراجعة الصورة السابقة."),
        "pz.err.avatarSize": ("头像无法压缩到支持的大小。", "The avatar couldn’t be made small enough.", "تعذّر تصغير الصورة الرمزية إلى الحجم المسموح."),
        "pz.err.autoShare": ("当前歌曲无法自动分享：%@", "The current song couldn’t be shared: %@", "تعذّرت مشاركة الأغنية الحالية: %@"),
        "pz.err.sign": ("无法签名广场信息：%@", "Couldn’t sign your Plaza update: %@", "تعذّر توقيع تحديثك في الساحة: %@"),
        "pz.err.offlineRetry": ("广场连接断开，请连接后重试。", "The Plaza is disconnected. Reconnect and try again.", "الساحة غير متصلة. أعد الاتصال وحاول مرة أخرى."),
    ]

    // MARK: Moderation and community rules

    private static let moderation: [String: Entry] = [
        "mod.more": ("更多", "More", "المزيد"),
        "mod.report": ("举报", "Report", "إبلاغ"),
        "mod.block": ("拉黑", "Block", "حظر"),
        "mod.unblock": ("取消拉黑", "Unblock", "إلغاء الحظر"),
        "mod.reportTitle": ("举报「%@」", "Report %@", "الإبلاغ عن %@"),
        "mod.reportMessage": ("请选择原因。举报会发送给开发者处理，并立即为你隐藏此用户。", "Choose a reason. The report goes to the developer for review, and this person is hidden for you right away.", "اختر سببًا. يُرسَل البلاغ إلى المطوّر لمراجعته، ويُخفى هذا الشخص عنك فورًا."),
        "mod.reason.name": ("不当昵称", "Offensive nickname", "اسم مستعار مسيء"),
        "mod.reason.avatar": ("不当头像", "Offensive avatar", "صورة رمزية مسيئة"),
        "mod.reason.sexual": ("色情低俗", "Sexual content", "محتوى جنسي"),
        "mod.reason.harassment": ("骚扰、仇恨或暴力", "Harassment, hate or violence", "تحرّش أو كراهية أو عنف"),
        "mod.reason.copyright": ("侵犯版权", "Copyright infringement", "انتهاك حقوق النشر"),
        "mod.reason.spam": ("垃圾信息或诈骗", "Spam or scam", "رسائل مزعجة أو احتيال"),
        "mod.reason.other": ("其他", "Other", "أخرى"),
        "mod.reported": ("已收到举报，我们会在 24 小时内处理。此用户已为你隐藏。", "Thanks for reporting. We review reports within 24 hours. This person is now hidden for you.", "شكرًا على الإبلاغ. نراجع البلاغات خلال 24 ساعة. أصبح هذا الشخص مخفيًا عنك."),
        "mod.reportFailed": ("举报未能发送（%@）。此用户已为你隐藏，你也可以通过“邮件反馈”联系我们。", "The report couldn’t be sent (%@). This person is hidden for you; you can also reach us through Email Feedback.", "تعذّر إرسال البلاغ (%@). أصبح هذا الشخص مخفيًا عنك، ويمكنك أيضًا مراسلتنا عبر الملاحظات بالبريد."),
        "mod.blockTitle": ("拉黑「%@」？", "Block %@?", "حظر %@؟"),
        "mod.blockMessage": ("你将不再看到此用户及其听歌状态。可在 设置 → 已拉黑的用户 中取消。", "You won’t see this person or their songs anymore. You can undo this in Settings → Blocked People.", "لن ترى هذا الشخص أو أغانيه بعد الآن. يمكنك التراجع من الإعدادات ← المحظورون."),
        "mod.blockedUsers": ("已拉黑的用户", "Blocked People", "المحظورون"),
        "mod.noBlocked": ("你还没有拉黑任何人。", "You haven’t blocked anyone.", "لم تحظر أحدًا بعد."),
        "rules.title": ("广场社区规则", "Plaza Community Rules", "قواعد مجتمع الساحة"),
        "rules.link": ("社区规则", "Community Rules", "قواعد المجتمع"),
        "rules.agreeShare": ("同意并公开正在听", "Agree and Share What I’m Playing", "أوافق وأشارك ما أستمع إليه"),
        "rules.agreeBrowse": ("同意并仅浏览", "Agree and Browse Without Sharing", "أوافق وأتصفح دون مشاركة"),
        "rules.shareNotice": ("选择公开后，广场里的其他人可以看到你的昵称、已审核头像、所在城市、歌名、艺人和播放状态。此选择将持续生效，你可以随时在设置中关闭“公开正在听”。广场不会传输歌曲文件。", "Sharing turns on “Show what I’m playing”. Others in the Plaza can see your nickname, approved avatar, city, song title, artist and playback status. Sharing stays on until you turn it off in Settings. Song files are never shared.", "تؤدي المشاركة إلى تفعيل «إظهار ما أستمع إليه». يمكن للآخرين في الساحة رؤية اسمك المستعار وصورتك المعتمدة ومدينتك وعنوان الأغنية والفنان وحالة التشغيل. تستمر المشاركة حتى توقفها في الإعدادات. لا تتم مشاركة ملفات الأغاني."),
        "rules.gate": ("Candy 广场让你看到此刻和你一起听歌的人。进入前，请先阅读并同意社区规则。", "Candy Plaza shows who is listening with you right now. Please read and agree to the community rules first.", "تُظهر ساحة Candy من يستمع معك الآن. يُرجى قراءة قواعد المجتمع والموافقة عليها أولًا."),
        "rules.open": ("查看并同意", "Review and Agree", "المراجعة والموافقة"),
        "rules.body": (
            """
            AURU MUSIC 社区规则

            AURU MUSIC 对令人反感的内容和滥用行为零容忍。使用 Candy 广场即表示你同意：

            • 不使用色情、暴力、仇恨、歧视、骚扰、诈骗或违法的昵称和头像。
            • 请尊重他人版权，使用你有权公开的头像和昵称。
            • 不冒充他人，不发布垃圾信息或广告。

            你保留对自己内容的权利，并确认有权分享所提交的内容。送审时，你允许 AURU MUSIC 私下接收、保存和审核头像。开启分享时，你授予我们非独占、全球、免许可费的有限许可，仅为运行广场而临时存储、转发和展示昵称、获批头像、城市和听歌状态（含曲名、艺人）。关闭分享即撤回展示许可，节点缓存可能需要几分钟清除。此许可不涵盖歌曲文件。若法律或处理举报需要，我们可保留必要记录。

            如发现侵权，请在听众菜单选择举报并选择“侵犯版权”，或发邮件至 jenyhssy@gmail.com，说明权利归属、相关内容、出现位置或时间及联系方式。我们会核实并移除侵权内容，必要时限制违规用户。

            你可以随时举报或拉黑任何用户：在用户旁点“…”。拉黑会立即为你隐藏此人；举报会发送给开发者，我们会在 24 小时内处理。被多名用户举报的资料会被自动隐藏，违反规则的用户会被永久移出广场，恕不另行通知。
            """,
            """
            AURU MUSIC Community Rules

            AURU MUSIC has zero tolerance for objectionable content and abusive users. By using Candy Plaza you agree:

            • No sexual, violent, hateful, discriminatory, harassing, fraudulent or illegal nicknames or avatars.
            • Respect copyright and use only names and avatars you have permission to display.
            • Don’t impersonate others or post spam or ads.

            You keep your rights and confirm you may share what you submit. Submitting a photo allows AURU MUSIC to receive, store and review it privately. Enabling sharing grants us a limited, nonexclusive, worldwide, royalty-free license to temporarily store, relay and display your nickname, approved avatar, city and listening activity (including song title and artist) solely to operate the Plaza. Turning sharing off revokes display permission. Node caches may take a few minutes to clear. This license excludes song files. We may retain necessary records for reports or legal obligations.

            To report infringement, choose Copyright infringement in the listener report menu or email jenyhssy@gmail.com with your rights, the material, where or when it appeared and your contact details. We investigate, remove infringing content and restrict violators as appropriate.

            You can report or block anyone at any time with the “…” button next to them. Blocking hides that person for you immediately; reports go to the developer and are reviewed within 24 hours. Profiles reported by several people are hidden automatically, and people who break these rules are removed from the Plaza permanently without notice.
            """,
            """
            قواعد مجتمع AURU MUSIC

            لا يتسامح AURU MUSIC مطلقًا مع المحتوى المسيء أو المستخدمين المسيئين. باستخدامك ساحة Candy فإنك توافق على:

            • عدم استخدام أسماء مستعارة أو صور رمزية جنسية أو عنيفة أو تحضّ على الكراهية أو التمييز أو التحرّش أو الاحتيال أو مخالفة للقانون.
            • احترم حقوق النشر واستخدم فقط الأسماء والصور التي يحق لك عرضها.
            • عدم انتحال شخصية الآخرين أو نشر رسائل مزعجة أو إعلانات.

            تحتفظ بحقوقك وتؤكد أن لك الحق في مشاركة ما ترسله. عند إرسال الصورة تسمح لتطبيق AURU MUSIC باستلامها وحفظها ومراجعتها بشكل خاص. عند تفعيل المشاركة تمنحنا ترخيصًا محدودًا وغير حصري وعالميًا ودون رسوم لتخزين اسمك المستعار وصورتك المعتمدة ومدينتك وحالة الاستماع، بما فيها اسم الأغنية والفنان، مؤقتًا ونقلها وعرضها لتشغيل الساحة فقط. يُلغى إذن العرض عند إيقاف المشاركة وقد يستغرق مسح النسخ المؤقتة بضع دقائق. لا يشمل الترخيص ملفات الأغاني. قد نحتفظ بالسجلات اللازمة للبلاغات أو الالتزامات القانونية.

            للإبلاغ عن انتهاك اختر انتهاك حقوق النشر في قائمة الإبلاغ عن المستمع أو راسل jenyhssy@gmail.com مع بيان حقوقك والمحتوى ومكان ظهوره أو وقته ومعلومات التواصل. نتحقق من البلاغ ونزيل المحتوى المخالف ونقيّد المخالفين عند الحاجة.

            يمكنك الإبلاغ عن أي شخص أو حظره في أي وقت عبر زر «…» بجانبه. الحظر يخفي الشخص عنك فورًا، والبلاغات تُرسل إلى المطوّر وتُراجع خلال 24 ساعة. تُخفى تلقائيًا الملفات التي أبلغ عنها عدة أشخاص، ويُزال مخالفو هذه القواعد من الساحة نهائيًا دون إشعار.
            """
        ),
    ]

    // MARK: Legal documents

    private static let legal: [String: Entry] = [
        "privacyBody": (
            """
            AURU MUSIC 隐私政策

            生效日期：2026年12月14日

            AURU MUSIC（“本应用”）不需要注册账号，不含广告，不使用任何分析或追踪 SDK，不会出售你的数据。本政策说明本应用在什么情况下会处理哪些信息。

            1. 本地媒体与资料库
            你导入的歌曲、视频、歌词、封面，以及歌单、播放次数、最近播放和设置，都只保存在你的设备上，不会上传到开发者或任何第三方服务器。

            2. Candy 广场（可选）
            只有在你同意社区规则并打开“公开正在听”后，本应用才会向广场发布以下信息：你的昵称、已审核通过的头像、正在播放的歌名、艺人和播放状态、城市级大致位置。广场使用设备上随机生成的匿名身份（加密公钥），不与你的姓名、手机号或 Apple ID 关联。
            • 这些信息由开发者运营的节点服务器转发给其他在线用户。节点只在内存中保存在线状态，你离线后几分钟内删除，不保存歌曲文件。
            • 点击“保存并送审”会单独发送 96×96 的头像缩略图、广场身份、时间及签名，即使没有开启分享。待审图片仅供人工审核，审核处理后删除，运行中的服务定期清理超过 7 天的待审图片。获批后节点向客户端提供与广场身份和图片绑定的校验摘要，用于验证头像。移除头像会停止展示，申请删除待审副本或审核摘要请联系下方邮箱。

            • iOS 广场不发送或接收歌曲文件。
            • 关闭开关后，本应用立即停止公开和分享，并通知节点将你移出广场。

            3. 位置
            本应用只申请“大致位置”，不会获取精确定位，仅用于在广场地图上标出你所在的城市，且只在开启分享时使用。你拒绝授权时，节点会根据 IP 地址推断城市。可随时在系统设置中关闭定位权限。

            4. 举报与拉黑
            你拉黑的用户列表只保存在本机。举报某位用户时，本应用会把你的广场匿名身份、被举报者的身份、举报原因、对方的昵称和当前歌名发送到节点服务器，用于审核处理，最长保存 12 个月。

            5. 听歌识曲
            点击开始识别后，应用使用麦克风生成声音特征并交给 Apple ShazamKit 识别歌曲，不保存录音。

            6. 通知
            通知为可选项，只用于本机提示导入完成，不使用推送服务器。

            7. 第三方服务
            Apple ShazamKit 提供听歌识曲服务，按 Apple 的隐私政策处理声音特征。

            8. 儿童
            本应用不面向 13 岁以下儿童，也不会有意收集儿童的个人信息。

            9. 你的选择
            你可以随时关闭广场分享、修改昵称、移除头像、取消拉黑，或在系统设置中关闭定位、麦克风和通知权限。删除本应用会删除本机保存的资料库、歌单和播放记录。

            10. 联系我们
            如有隐私问题或删除请求，请通过 App 内“设置 → 邮件反馈”或发送邮件至 jenyhssy@gmail.com 联系我们。

            11. 政策更新
            本政策如有变化，新版本会随应用更新并在设置中显示。
            """,
            """
            AURU MUSIC Privacy Policy

            Effective: December 14, 2026

            AURU MUSIC (“the app”) needs no account, shows no ads, uses no analytics or tracking SDKs and never sells your data. This policy explains what the app handles and when.

            1. Local Media and Library
            The songs, videos, lyrics and artwork you import, and your playlists, play counts, recently played list and settings, stay on your device. They are not uploaded to the developer or any third party.

            2. Candy Plaza (optional)
            Only after you agree to the community rules and turn on “Show what I’m playing” does the app publish to the Plaza: your nickname, your approved avatar, the title, artist and playback state of the song you’re playing and your approximate city. The Plaza uses a random anonymous identity created on your device (a cryptographic public key); it is not linked to your name, phone number or Apple ID.
            • The developer’s node servers relay this information to other people online. Nodes keep online status in memory only, delete it a few minutes after you go offline, and never store song files.
            • Save & Submit separately sends a 96×96 thumbnail, Plaza ID, timestamp and signature even if sharing is off. Pending images are private to human reviewers and deleted after review. The running service periodically clears pending images older than seven days. Nodes provide clients with approved digests tied to the image and Plaza ID for verification. Removing a photo stops its display. Contact us below to erase a pending copy or approval digest.

            • The iOS Plaza does not send or receive song files.
            • Turning the switch off stops publishing and sharing immediately and tells the nodes to remove you from the Plaza.

            3. Location
            The app asks only for approximate location, never your precise position, to mark your city on the Plaza globe, and only while sharing is on. If you decline, the node estimates your city from your IP address. You can turn location off in iOS Settings at any time.

            4. Reporting and Blocking
            Your block list stays on your device. When you report someone, the app sends your anonymous Plaza identity, theirs, the reason, and their nickname and current song to the node servers for review. Reports are kept for up to 12 months.

            5. Music Recognition
            When you start recognition, the app uses your microphone to create an audio signature for Apple ShazamKit to identify the song. The app does not save recordings.

            6. Notifications
            Notifications are optional and only announce finished imports on your device. No push server is used.

            7. Third-Party Services
            Apple ShazamKit processes audio signatures under Apple’s privacy policy.

            8. Children
            The app is not directed at children under 13 and does not knowingly collect their personal information.

            9. Your Choices
            You can turn Plaza sharing off, change your nickname, remove your avatar or unblock people at any time, and turn off location, microphone and notification access in iOS Settings. Deleting the app deletes the library, playlists and play history stored on your device.

            10. Contact
            For privacy questions or deletion requests, use Settings → Email Feedback in the app or write to jenyhssy@gmail.com.

            11. Changes
            If this policy changes, the new version ships with an app update and appears in Settings.
            """,
            """
            سياسة خصوصية AURU MUSIC

            تاريخ السريان: 14 ديسمبر 2026

            لا يحتاج AURU MUSIC («التطبيق») إلى حساب، ولا يعرض إعلانات، ولا يستخدم أي أدوات تحليل أو تتبّع، ولا يبيع بياناتك أبدًا. توضّح هذه السياسة ما يعالجه التطبيق ومتى.

            1. الوسائط المحلية والمكتبة
            تبقى الأغاني والفيديوهات والكلمات والأغلفة التي تستوردها، وكذلك قوائم التشغيل وعدد مرات التشغيل وقائمة المُشغَّلة مؤخرًا والإعدادات، على جهازك فقط، ولا تُرفع إلى المطوّر أو أي جهة خارجية.

            2. ساحة Candy (اختيارية)
            لا ينشر التطبيق في الساحة إلا بعد موافقتك على قواعد المجتمع وتفعيل «إظهار ما أستمع إليه»، وينشر حينها: اسمك المستعار، وصورتك الرمزية المعتمدة، وعنوان الأغنية التي تستمع إليها وفنانها وحالة التشغيل، ومدينتك التقريبية. تستخدم الساحة هوية مجهولة عشوائية تُنشأ على جهازك (مفتاح تشفير عام) ولا ترتبط باسمك أو رقم هاتفك أو Apple ID.
            • تنقل خوادم المطوّر هذه المعلومات إلى المتصلين الآخرين. تحتفظ الخوادم بحالة الاتصال في الذاكرة فقط وتحذفها بعد دقائق من انقطاعك، ولا تخزّن ملفات الأغاني.
            • يرسل خيار الحفظ والإرسال بشكل منفصل صورة مصغّرة بحجم 96×96 ومعرّف الساحة والوقت والتوقيع حتى عند إيقاف المشاركة. الصور المعلّقة مخصّصة للمراجعين فقط وتُحذف بعد المراجعة. تحذف الخدمة أثناء تشغيلها دوريًا الصور المعلّقة لأكثر من سبعة أيام. توفّر العُقد للتطبيق بصمات الصور المعتمدة المرتبطة بمعرّف الساحة للتحقق منها. تؤدي إزالة الصورة إلى إيقاف عرضها. لحذف نسخة قيد المراجعة أو بصمة الموافقة تواصل معنا أدناه.

            • لا ترسل الساحة في تطبيق iOS ملفات الأغاني ولا تستقبلها.
            • إيقاف المفتاح يوقف النشر والمشاركة فورًا ويطلب من الخوادم إزالتك من الساحة.

            3. الموقع
            يطلب التطبيق الموقع التقريبي فقط، ولا يطلب موقعك الدقيق أبدًا، وذلك لتحديد مدينتك على كرة الساحة وأثناء تفعيل المشاركة فقط. إذا رفضت، يقدّر الخادم مدينتك من عنوان IP. يمكنك إيقاف الموقع من إعدادات iOS في أي وقت.

            4. الإبلاغ والحظر
            تبقى قائمة المحظورين على جهازك. عند الإبلاغ عن شخص، يرسل التطبيق هويتك المجهولة في الساحة وهويته وسبب البلاغ واسمه المستعار وأغنيته الحالية إلى الخوادم للمراجعة. تُحفظ البلاغات لمدة أقصاها 12 شهرًا.

            5. التعرّف على الموسيقى
            عند بدء التعرّف، يستخدم التطبيق الميكروفون لإنشاء بصمة صوتية لتحديد الأغنية عبر Apple ShazamKit. لا يحفظ التطبيق التسجيلات.

            6. الإشعارات
            الإشعارات اختيارية وتُعلمك على جهازك باكتمال الاستيراد فقط، دون أي خادم إشعارات.

            7. خدمات الجهات الخارجية
            تعالج خدمة Apple ShazamKit البصمات الصوتية وفقًا لسياسة خصوصية Apple.

            8. الأطفال
            التطبيق غير موجّه للأطفال دون 13 عامًا، ولا يجمع معلوماتهم الشخصية عن قصد.

            9. خياراتك
            يمكنك في أي وقت إيقاف المشاركة في الساحة، وتغيير اسمك المستعار، وإزالة صورتك الرمزية، وإلغاء الحظر، وإيقاف الوصول إلى الموقع والميكروفون والإشعارات من إعدادات iOS. حذف التطبيق يحذف المكتبة وقوائم التشغيل وسجل التشغيل المحفوظة على جهازك.

            10. التواصل
            لأسئلة الخصوصية أو طلبات الحذف، استخدم الإعدادات ← ملاحظات عبر البريد في التطبيق أو راسلنا على jenyhssy@gmail.com.

            11. التحديثات
            إذا تغيّرت هذه السياسة، تصدر النسخة الجديدة مع تحديث للتطبيق وتظهر في الإعدادات.
            """
        ),
        "termsBody": (
            """
            AURU MUSIC 服务条款

            生效日期：2026年12月14日

            1. 接受条款
            使用本应用即表示你同意本条款及隐私政策。如不同意，请停止使用本应用。

            2. 应用用途
            本应用用于管理和播放你合法持有的本地音频及视频文件。本应用不提供、托管或销售任何音乐和视频内容，你应自行负责文件的来源、备份和合法使用。

            3. Candy 广场与社区规则
            Candy 广场是可选功能。使用广场前你需要同意社区规则。我们对令人反感的内容和滥用行为零容忍：禁止使用色情、暴力、仇恨、歧视、骚扰、诈骗或违法的昵称和头像，禁止冒充他人或发布垃圾信息。

            你保留对自己内容的权利，并确认有权分享所提交的内容。送审时，你允许 AURU MUSIC 私下接收、保存和审核头像。开启分享时，你授予我们非独占、全球、免许可费的有限许可，仅为运行广场而临时存储、转发和展示昵称、获批头像、城市和听歌状态（含曲名、艺人）。关闭分享即撤回展示许可，节点缓存可能需要几分钟清除。此许可不涵盖歌曲文件。若法律或处理举报需要，我们可保留必要记录。

            如发现侵权，请在听众菜单选择举报并选择“侵犯版权”，或发邮件至 jenyhssy@gmail.com，说明权利归属、相关内容、出现位置或时间及联系方式。我们会核实并移除侵权内容，必要时限制违规用户。

            4. 举报、拉黑与处理
            你可以随时举报或拉黑其他用户。我们会在 24 小时内处理举报，对违规内容予以隐藏，并将违规用户永久移出广场。被多名用户举报的资料会被自动隐藏。我们可以在不另行通知的情况下限制或终止任何用户使用广场。

            5. 第三方服务
            听歌识曲由 Apple ShazamKit 提供，服务可用性可能发生变化。

            6. 文件操作
            应用提供从资料库移除或删除本地文件的选项。删除本地文件可能无法恢复，请在操作前自行备份。

            7. 免责声明
            应用按现状提供。在法律允许的范围内，开发者不对设备故障、误删除、第三方服务中断、其他用户分享的内容或其他不可控原因造成的损失负责。

            8. 条款更新
            条款如有调整，将随应用版本更新并在设置中提供最新文本。
            """,
            """
            AURU MUSIC Terms of Service

            Effective: December 14, 2026

            1. Acceptance
            By using this app you agree to these terms and the Privacy Policy. If you disagree, stop using the app.

            2. Purpose
            The app manages and plays local audio and video files that you lawfully possess. It does not provide, host or sell music or video; you are responsible for your files’ source, backup and lawful use.

            3. Candy Plaza and Community Rules
            Candy Plaza is optional and requires agreeing to the community rules first. There is zero tolerance for objectionable content and abusive users: no sexual, violent, hateful, discriminatory, harassing, fraudulent or illegal nicknames or avatars, no impersonation or spam.

            You keep your rights and confirm you may share what you submit. Submitting a photo allows AURU MUSIC to receive, store and review it privately. Enabling sharing grants us a limited, nonexclusive, worldwide, royalty-free license to temporarily store, relay and display your nickname, approved avatar, city and listening activity (including song title and artist) solely to operate the Plaza. Turning sharing off revokes display permission. Node caches may take a few minutes to clear. This license excludes song files. We may retain necessary records for reports or legal obligations.

            To report infringement, choose Copyright infringement in the listener report menu or email jenyhssy@gmail.com with your rights, the material, where or when it appeared and your contact details. We investigate, remove infringing content and restrict violators as appropriate.

            4. Reports, Blocking and Enforcement
            You can report or block other people at any time. Reports are reviewed within 24 hours; offending content is hidden and offending users are removed from the Plaza permanently. Profiles reported by several people are hidden automatically. We may limit or end anyone’s access to the Plaza without notice.

            5. Third-Party Services
            Music recognition uses Apple ShazamKit and is subject to its terms and availability.

            6. File Operations
            The app can remove library entries or delete local files. Deleted local files may be unrecoverable; keep your own backups.

            7. Disclaimer
            The app is provided as-is. To the extent permitted by law, the developer is not responsible for loss caused by device failure, accidental deletion, third-party interruption, content shared by other users, or events outside the developer’s control.

            8. Updates
            Revised terms ship with an app update and appear in Settings.
            """,
            """
            شروط خدمة AURU MUSIC

            تاريخ السريان: 14 ديسمبر 2026

            1. القبول
            باستخدامك هذا التطبيق فإنك توافق على هذه الشروط وعلى سياسة الخصوصية. إذا لم توافق، فتوقف عن استخدامه.

            2. الغرض
            يدير التطبيق ملفات الصوت والفيديو المحلية التي تملكها بصورة مشروعة ويشغّلها. لا يوفّر التطبيق أي موسيقى أو فيديو ولا يستضيفها ولا يبيعها، وأنت مسؤول عن مصدر ملفاتك ونسخها الاحتياطية واستخدامها المشروع.

            3. ساحة Candy وقواعد المجتمع
            ساحة Candy اختيارية وتتطلب الموافقة على قواعد المجتمع أولًا. لا تسامح مطلقًا مع المحتوى المسيء والمستخدمين المسيئين: يُمنع استخدام أسماء مستعارة أو صور رمزية جنسية أو عنيفة أو تحضّ على الكراهية أو التمييز أو التحرّش أو الاحتيال أو مخالفة للقانون، ويُمنع انتحال الشخصية والرسائل المزعجة.

            تحتفظ بحقوقك وتؤكد أن لك الحق في مشاركة ما ترسله. عند إرسال الصورة تسمح لتطبيق AURU MUSIC باستلامها وحفظها ومراجعتها بشكل خاص. عند تفعيل المشاركة تمنحنا ترخيصًا محدودًا وغير حصري وعالميًا ودون رسوم لتخزين اسمك المستعار وصورتك المعتمدة ومدينتك وحالة الاستماع، بما فيها اسم الأغنية والفنان، مؤقتًا ونقلها وعرضها لتشغيل الساحة فقط. يُلغى إذن العرض عند إيقاف المشاركة وقد يستغرق مسح النسخ المؤقتة بضع دقائق. لا يشمل الترخيص ملفات الأغاني. قد نحتفظ بالسجلات اللازمة للبلاغات أو الالتزامات القانونية.

            للإبلاغ عن انتهاك اختر انتهاك حقوق النشر في قائمة الإبلاغ عن المستمع أو راسل jenyhssy@gmail.com مع بيان حقوقك والمحتوى ومكان ظهوره أو وقته ومعلومات التواصل. نتحقق من البلاغ ونزيل المحتوى المخالف ونقيّد المخالفين عند الحاجة.

            4. البلاغات والحظر والتنفيذ
            يمكنك الإبلاغ عن الآخرين أو حظرهم في أي وقت. تُراجع البلاغات خلال 24 ساعة؛ ويُخفى المحتوى المخالف ويُزال المخالفون من الساحة نهائيًا. تُخفى تلقائيًا الملفات التي أبلغ عنها عدة أشخاص. يحق لنا تقييد وصول أي شخص إلى الساحة أو إنهاؤه دون إشعار.

            5. خدمات الجهات الخارجية
            تخضع خدمة التعرّف على الموسيقى عبر Apple ShazamKit لشروطها ومدى توفرها.

            6. عمليات الملفات
            يمكن للتطبيق إزالة عناصر من المكتبة أو حذف الملفات المحلية. قد يتعذّر استرجاع الملفات المحذوفة؛ احتفظ بنسخك الاحتياطية.

            7. إخلاء المسؤولية
            يُقدَّم التطبيق «كما هو». وفي الحدود التي يسمح بها القانون، لا يتحمّل المطوّر مسؤولية الخسائر الناتجة عن أعطال الأجهزة أو الحذف غير المقصود أو انقطاع خدمات الجهات الخارجية أو المحتوى الذي يشاركه مستخدمون آخرون أو أي أحداث خارجة عن سيطرته.

            8. التحديثات
            تصدر الشروط المعدّلة مع تحديث للتطبيق وتظهر في الإعدادات.
            """
        ),
    ]
}
