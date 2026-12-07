// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get changeCurrentNoteTemplate => '更换模板';

  @override
  String get deleteCurrentNote => '删除笔记';

  @override
  String get confirmDeleteCurrentNote => '删除这篇笔记？';

  @override
  String get trashSingleNoteDetail => '这篇笔记将移入回收站，可以恢复。';

  @override
  String get recorderSelectForOperation => '请在“我的录音卡”中选择本次操作已登记的录音卡。';

  @override
  String get recorderDeviceFound => '已找到录音卡';

  @override
  String get recorderDeviceDisconnected => '录音卡未连接';

  @override
  String get recorderIdentityTimeout => '蓝牙已连接，但录音卡未返回硬件标识。请核对手边的录音卡，再确认授权。';

  @override
  String get recorderIdentityAfterAuthTimeout =>
      '已收到授权回执，但录音卡仍未返回硬件标识，无法完成设备核验。';

  @override
  String get recorderHardwareMismatch => '录音卡返回的硬件标识与已登记信息不符，已断开连接，未读取录音。';

  @override
  String get recorderPairingDenied => '录音卡拒绝了当前账号的密钥。请在原绑定账号中检查设备归属。';

  @override
  String get recorderPairingDisconnected => '硬件标识核验完成前录音卡已断开，请重新连接。';

  @override
  String get recorderPairingAuthFailed => '无法核验录音卡的授权信息。';

  @override
  String get recorderPairingOwnerUnknown => '无法核验录音卡的账号归属。';

  @override
  String get recorderAuthorizeDevice => '授权这张录音卡';

  @override
  String get recorderPhysicalConsent =>
      '请确认这是你手边的录音卡。未绑定的卡会写入你的账号密钥。核验硬件标识和归属后，卡上的录音可同步到你的账号。';

  @override
  String get recorderOperationConsent =>
      '请确认这是正在办理设备操作的那张录音卡。Teno 将核验授权和硬件标识，再继续该操作。';

  @override
  String get recorderConfirmAuthorization => '确认并授权';

  @override
  String get home => '首页';

  @override
  String get assistant => '助手';

  @override
  String get settings => '设置';

  @override
  String get library => '资料库';

  @override
  String get interfaceLanguage => '界面语言';

  @override
  String get followSystem => '跟随系统';

  @override
  String get languageHint => '新笔记默认跟随界面语言生成。已有录音、笔记和问答保持不变。';

  @override
  String get appearanceLanguage => '外观与语言';

  @override
  String get privacyData => '隐私与数据';

  @override
  String get recorderRecording => '录音器与录音';

  @override
  String get brief => '简报';

  @override
  String get recentRecordings => '最近录音';

  @override
  String get viewAll => '查看全部';

  @override
  String get source => '来源';

  @override
  String get notes => '笔记';

  @override
  String get overview => '概览';

  @override
  String get search => '搜索';

  @override
  String get importFiles => '导入文件';

  @override
  String get startRecording => '开始录音';

  @override
  String get myRecorder => '我的录音器';

  @override
  String get newNote => '新建笔记';

  @override
  String get versions => '版本';

  @override
  String get topics => '主题目录';

  @override
  String get save => '保存';

  @override
  String get cancel => '取消';

  @override
  String get close => '关闭';

  @override
  String get back => '返回';

  @override
  String get done => '完成';

  @override
  String get retry => '重试';

  @override
  String get loading => '加载中…';

  @override
  String get emptyBrief => '最近一份已保存笔记的概览会显示在这里。';

  @override
  String get briefSource => '来自已保存的笔记';

  @override
  String get noNotes => '暂无已保存笔记';

  @override
  String get firstRecording => '从一段值得留下的录音开始。';

  @override
  String get firstRecordingHint => '导入一段音频，在这里整理转写、笔记和来源。';

  @override
  String get assistantTitle => '我可以帮你回顾录音';

  @override
  String get assistantHint => '基于你的录音和笔记回答，并在需要时给出来源时间点。';

  @override
  String get personalAccount => '个人账户';

  @override
  String selectedCount(int count) {
    return '已选 $count 项';
  }

  @override
  String briefVersion(String title, String version) {
    return '来自 $title · v$version';
  }

  @override
  String topicCount(int count) {
    return '$count 个主题';
  }

  @override
  String sourceCount(int count) {
    return '$count 个来源';
  }

  @override
  String get label7e1b0d5641f2 => '账号';

  @override
  String get labelf521e4248c6d => '账号与安全';

  @override
  String get label6c4b5440e570 => '账号已切换，请重新打开录音。';

  @override
  String get label8a7dfc4957be => '账号已切换，请重新加载此页。';

  @override
  String get label7874b13aeec1 => '录制音频、导入文件，或创建笔记。';

  @override
  String get label88f3f837facd => '请填写标题和摘要要求。';

  @override
  String get label0f01d14cacf0 => '添加来源';

  @override
  String get label57d208bc0d04 => '新增日程';

  @override
  String get label5f0580aa7e39 => '添加重点';

  @override
  String get label75d9b95a566f => '新增子文件夹';

  @override
  String get labela52ace420f21 => '全部';

  @override
  String get labelbffc49b558cf => '全部云端录音';

  @override
  String get label2c92a471fdfc => '全部录音';

  @override
  String get labela4717b6543d6 => '不限日期';

  @override
  String get label772c230c059d => '所有使用此链接的人都将无法访问。';

  @override
  String get labelb0d015fdadc3 => '应用锁';

  @override
  String get label1862f6ab9820 => '应用于下一次录音。录音结束后会处理完整音频。';

  @override
  String get labela71379918f19 => 'Ask Teno';

  @override
  String get label717367d1bd24 => '围绕你的录音提出问题。';

  @override
  String get label440c2d0c3740 => '询问这段录音';

  @override
  String get label813bfccd9116 => '询问录音内容';

  @override
  String get label844fb4bf3408 => '针对这段录音提问';

  @override
  String get labeldb41f0c39aaf => '针对你的录音提问';

  @override
  String get label46b396c85919 => '一眼回顾';

  @override
  String get label5e3176c01225 => 'AI 生成 · 请核对关键信息';

  @override
  String get labelbc1b88907d3b => '音频';

  @override
  String get label00140e8ad0ea => '音频与转写';

  @override
  String get label8d8e1aff4a6f => '音视频 · 最多 120 分钟 / 250 MiB';

  @override
  String get labelfe629dea74ec => '音频校验失败';

  @override
  String get label656fb6ded904 => '笔记生成过程中，音频会保留。';

  @override
  String get label0be233af17d9 => '音频语言';

  @override
  String get label419a6c580fbd => '音频设置';

  @override
  String get labeld461a493a375 => '自动识别';

  @override
  String get label179fd3261edf => '自动处理';

  @override
  String get label00b76f172d63 => '自动上传新的录音和导入文件，生成转写与摘要。';

  @override
  String get label6209c5481977 => '自动上传已保存的音频，生成转写与摘要。';

  @override
  String get label48d57e9d4911 => '后退 15 秒';

  @override
  String get label008e42d22277 => '返回资料库';

  @override
  String get labeldfcb7c1619d5 => '电量';

  @override
  String get labeld83ab68f7428 => '最相关';

  @override
  String get label0f82b87c1954 => '请将 JWD 录音器靠近手机';

  @override
  String get label359ca59af29e => '浏览器导入';

  @override
  String get label9bc6697e3dc9 => '导入文件继续归属此账号。进行中的上传将停止，重新登录后可重试。';

  @override
  String get label2456433596a1 => '预览与导出缓存';

  @override
  String get labeld5d0a30b517e => '日历';

  @override
  String get label84110d11d312 => '日历操作';

  @override
  String get label0e826ce50ae6 => '记录重要画面';

  @override
  String get label292c06f0045a => '分类';

  @override
  String get label9831375bc651 => '章节';

  @override
  String get label460b3a7da007 => '对话';

  @override
  String get label05a05aa2fd48 => '对话历史';

  @override
  String get label916702c8589f => '请对照引用的原始录音核对回答。';

  @override
  String get label4e8780f8aa73 => '重要内容请对照引用来源核对。';

  @override
  String get label473763cd02d9 => '正在验证录音服务…';

  @override
  String get label8a9779f42128 => '中文';

  @override
  String get label92181d4a51d4 => '选择格式';

  @override
  String get labelda0f63e19741 => '选择内容';

  @override
  String get labela98b1d3e5ceb => '选择包含的内容';

  @override
  String get label343b5a9c7fd6 => '选择日期';

  @override
  String get label79c6c7ad4ad7 => '选择日期';

  @override
  String get labelfc29d2cd66c0 => '最多选择 30 段已有转写的录音。';

  @override
  String get label108e4eec572c => '自动整理转写';

  @override
  String get labeld00e4df0930c => '整理稿尚未生成。';

  @override
  String get labeld33461e6c0b6 => '清理缓存';

  @override
  String get label39041f7b9262 => '清理缓存文件？';

  @override
  String get label3b7ea51793e9 => '清空搜索';

  @override
  String get label95d460729621 => '清空搜索历史';

  @override
  String get labeld8232cf4eb24 => '收起键盘';

  @override
  String get labela600b900f83d => '关闭面板';

  @override
  String get label2b7aa8894c21 => '云端处理';

  @override
  String get label838991b2b94f => '云端处理已关闭。导入文件保留在本机，点击“上传并处理”后才会上传。';

  @override
  String get label8adaed39e1a2 => '云端处理已开启。导入文件先保存到本机，再自动上传并处理。';

  @override
  String get label2187c26af752 => '有网络时，新录音默认自动上传。可在设置中调整云端处理。';

  @override
  String get labela293e2e43fd2 => '兼容扫描';

  @override
  String get label7810980ade40 => '完整文件经校验并保存到本机后才会上传。传输中断可重连重试，不会自动删除设备原文件。';

  @override
  String get label9d989f15c1c5 => '录音和导入文件上传后仍保留在本机。请保留应用，以保留这些本机副本。';

  @override
  String get label060f79ce72a8 => '录音和导入文件上传后仍保留在本机。历史文件仅在你主动操作时上传。';

  @override
  String get labelc8d900f3aeed => '完整录音会自动保存在本机。云端上传不会删除本机录音。';

  @override
  String get labeleebdd24a77d9 => '确认';

  @override
  String get label5b27ed7fa9dd =>
      '连接 JWD 录音器并验证服务后，使用设备密钥授权。请保管原密钥，以便在其他手机上连接。';

  @override
  String get labelac593f874557 => '连接录音器';

  @override
  String get label40f9815ebd38 => '不登录，先连接录音器';

  @override
  String get label9e7eba0b97c9 => '连接手机日历';

  @override
  String get label9639916d9dfb => '连接录音器';

  @override
  String get label1ca37334ccfa => '连接你的录音器';

  @override
  String get label62d0bfa77e96 => '连接录音器并保留原设备密钥。重连不会自动开录；蓝牙断开也不代表设备已停止录音。';

  @override
  String get label8b53877af85c => '连接录音器，记录下一次对话。';

  @override
  String get label47bd29075f8b => '内容';

  @override
  String get label31fbef162594 => '继续';

  @override
  String get label37145972530b => '接上文';

  @override
  String get labele21f935f11d7 => '复制';

  @override
  String get labelf81b58cb3b7c => '复制 / 导出';

  @override
  String get labeld888b94d692e => '复制笔记';

  @override
  String get labelb749e205302c => '复制到剪贴板';

  @override
  String get labelfa8d84566676 => '封面';

  @override
  String get label4759498ac2a7 => '新建';

  @override
  String get label4993a031ed5a => '从录音或笔记创建分享链接。';

  @override
  String get label6eb05a41f7e6 => '创建分享链接后，持有链接的人可访问所选内容。';

  @override
  String get labele6b850cff6af => '创建链接';

  @override
  String get label7dc9c0adaca0 => '创建模板';

  @override
  String get labelf9182f6f2dc8 => '我创建的';

  @override
  String get label26756b8c8a6e => '正在创建链接…';

  @override
  String get labele0d1b68224bf => '当前';

  @override
  String get label60acc53f13a5 => '深色';

  @override
  String get labelfa91f7628ea5 => '创建时间';

  @override
  String get label5b7e27d5a077 => '创建时间 · 最新优先';

  @override
  String get labelc4709b234134 => '创建时间 · 最早优先';

  @override
  String get labeleb5e7a5e3d68 => '更新时间';

  @override
  String get label45b575b18fb2 => '更新时间 · 最新优先';

  @override
  String get label8061bfb29ce8 => '日期范围';

  @override
  String get label0372d70a4fd5 => '设置默认语言、说话人标签和转写整理方式。';

  @override
  String get labeleb4dd2202ac2 => '默认摘要';

  @override
  String get labele2d0a54968ea => '删除';

  @override
  String get labelb872a42ed4cc => '删除日程';

  @override
  String get label113be1f69f41 => '删除此日程？';

  @override
  String get label39f35f2d44d6 => '删除文件夹';

  @override
  String get label28b4629208db => '删除此文件夹？';

  @override
  String get label6a6dd3ce6ae2 => '删除本机副本';

  @override
  String get labelba9f45a1c2d6 => '删除本机副本？';

  @override
  String get label280b10c89cc4 => '永久删除';

  @override
  String get labelc1b15a371248 => '永久删除？';

  @override
  String get labelda9a9b350675 => '删除模板';

  @override
  String get labele1d84431b905 => '删除此模板？';

  @override
  String get labelc13e8743fff5 => '删除的云端录音会出现在这里。';

  @override
  String get label14f912855ddb => '备份设备密钥';

  @override
  String get labelada711324c39 => '丢弃待导入文件';

  @override
  String get labelacfc5be785a9 => '断开连接';

  @override
  String get labelb4e929d8bcfe => '文档';

  @override
  String get labele9ca7472dee6 => '移入文件夹';

  @override
  String get label464c4ffd019e => '编辑';

  @override
  String get label4f97831c321a => '编辑本机笔记';

  @override
  String get label299e604ccff3 => '编辑笔记';

  @override
  String get label0e3eb67d72e9 => '编辑段落';

  @override
  String get labelc04f3d9cb841 => '编辑摘要';

  @override
  String get label176a44212e88 => '编辑标题';

  @override
  String get label08d4e40d7c51 => '编辑转写';

  @override
  String get labela440abe23574 => '编辑稿';

  @override
  String get label74a1be251418 => '这里的编辑仅更新本机笔记。原上传时附带的笔记继续保留在服务器。';

  @override
  String get labele9d41512971a => '笔记结束';

  @override
  String get labelba118bf7fc9c => 'English';

  @override
  String get label258ad01aae4c => '输入起止秒数，用逗号分隔。';

  @override
  String get label4e1f49a9c8ae => '日程';

  @override
  String get label8ec4602ce4a2 => '日程标题';

  @override
  String get label74100229729d => '已有笔记的生成内容会保留。';

  @override
  String get label83f51733c819 => '已有摘要会保留。';

  @override
  String get label3664895579f0 => '导出';

  @override
  String get label6888c0a35c11 => '导出与分享';

  @override
  String get label1e74a176a3dd => '导出为';

  @override
  String get labelcd6d4c5ea371 => '导出音频';

  @override
  String get labelf066ead78e58 => '导出笔记';

  @override
  String get labeld106178565fd => '导出原文件';

  @override
  String get labelf6aee6b20fe9 => '导出转写';

  @override
  String get label6ab7f7d9e711 => '正在提取文字，原文件已保存。';

  @override
  String get labelac67507227ad => '收藏模板';

  @override
  String get label7a1f2a83aca9 => '收藏';

  @override
  String get label50009ce1da4d => '文件';

  @override
  String get labelb163fad90bee => '文件选项';

  @override
  String get labelb3b9efed9c4d => '文件暂不可用';

  @override
  String get labelabc7e9892806 => '文件';

  @override
  String get labeledfdb024f059 =>
      '文件已保存在此浏览器中。点击“上传并处理”后发送至当前账号，上传完成前请保持此标签页打开。';

  @override
  String get labele5a5c0df54fc => '文件会继续保留在资料库。';

  @override
  String get labeldead605b2f80 => '选择导入的文件会出现在这里。';

  @override
  String get label822b2ae4542b => '查找';

  @override
  String get labelf8c805bd6a45 => '查找与替换';

  @override
  String get label7337c292a757 => '查找对话';

  @override
  String get label4230011827fe => '查找文件';

  @override
  String get labeld543a6e1672a => '查找录音器';

  @override
  String get labelb8a514901391 => '找出重要细节';

  @override
  String get label74ccd4330384 => '文件夹';

  @override
  String get labele37afba74564 => '文件夹选项';

  @override
  String get labelc4d6bb200f4c => '文件夹';

  @override
  String get labeld383fef33b8f => '跟随播放';

  @override
  String get label2ba88fa96208 => '已使用过 Teno 的设备请输入原设备密钥。只有未绑定设备才使用新密钥。';

  @override
  String get label2f343666aaa8 => '格式';

  @override
  String get label19190cce5524 => '前进 15 秒';

  @override
  String get label6754c0ab7f8f => '从文件导入';

  @override
  String get label687c53cb1fb7 => '从照片导入';

  @override
  String get label5052681b30b0 => '从其他应用导入';

  @override
  String get labelc910d474dcd7 => '通用';

  @override
  String get label49e49bb4401e => '生成';

  @override
  String get label9414748cad34 => '生成整理稿';

  @override
  String get labelab35d87baddf => '生成摘要';

  @override
  String get label8c8afc5edbe9 => '生成内容的语言';

  @override
  String get label40536dd8a0e2 => '生成设置';

  @override
  String get label467c73ec9baf => 'HTTPS 服务器';

  @override
  String get label7a34ff85344e => '帮助与支持';

  @override
  String get labele2f55c84f3b4 => '帮助中心';

  @override
  String get label5cb5d4286696 => '收起其他设备';

  @override
  String get label07ccd15df32a => '重点';

  @override
  String get label6e517828c3d8 => '重点标记';

  @override
  String get label66bc5802319d => '首页 → 导入文件，选择文件或照片。也可以在其他应用中点击“分享 → Teno”。';

  @override
  String get label59c2eaa21578 =>
      '首页 → 导入文件，选择文件后点击“上传并处理”。上传完成前请保持标签页打开，之后服务器会继续处理。';

  @override
  String get labelb9e9d6be1bcf => '今天想了解什么？';

  @override
  String get labela8bb3b086be4 => '图片 · 20 MB　文档 · 15 MB　文本 · 2 MB';

  @override
  String get label2cff9baabf56 => '导入';

  @override
  String get labeldb5f9fda6639 => '导入文件，开始你的第一篇笔记。';

  @override
  String get label5f25f9f40b7a => '导入并处理';

  @override
  String get label03c4ac096cd8 => '导入日历文件';

  @override
  String get label6f190ac40487 => '导入限制';

  @override
  String get label321f179c80ba => '已导入';

  @override
  String get label7df60b64e7ef => '导入记录';

  @override
  String get label81d985062c52 => '此浏览器';

  @override
  String get label4effe447355c => '访谈';

  @override
  String get label4c2f6b585573 => 'JSON 包含完整的结构化内容及来源引用。';

  @override
  String get label746d2d32f63b => '疑似 JWD 设备 · 点击验证并连接';

  @override
  String get label1cef75aa83ee => '请保留原文件，浏览器存储可能被清理或回收。';

  @override
  String get labelc925a0fbcc77 => '要点';

  @override
  String get labelcdfa2a966fc3 => '要点 · 每行一条';

  @override
  String get label8c710d7b2497 => '录音和导入音频会自动识别语言。';

  @override
  String get label8b45bb20e077 => '学习';

  @override
  String get labeld7cd25137fff => '资料库选项';

  @override
  String get labeldbcd5e7bb7a0 => '浅色';

  @override
  String get label60ec2d7bb78f => '关联日程';

  @override
  String get label5a55f779d975 => '链接有效期';

  @override
  String get label3d72409411ac => '实时预览已关闭 · 设置 > 录音器';

  @override
  String get label868345e0521a => '实时文字仅供预览，完整录音保存并上传后会再次处理。';

  @override
  String get labeld17c23100fda => '实时文字仅供预览，录音结束后会处理完整音频，生成最终转写与摘要。';

  @override
  String get label20611c3780d1 => '实时转写';

  @override
  String get label7adfd01e422a => '实时转写预览';

  @override
  String get labelac8991ef0101 => '加载更多';

  @override
  String get label267c8973271e => '本机副本';

  @override
  String get labelf6ecab810535 => '本机文件';

  @override
  String get labelbdb955a9c88d => '本机文件和录音器密钥会继续保留在本机，归属原账号。';

  @override
  String get labelb7d2bf6f1057 => '本机录音';

  @override
  String get label622410bb0aa1 => '本机录音笔记';

  @override
  String get label3e2b34b888f3 => '本机录音';

  @override
  String get label49dc52ab360e => '本机录音和设备密钥会保留。重新登录同一账号可继续访问。';

  @override
  String get labeld62f03d8ff00 => '本机存储';

  @override
  String get label029757c8ca0d => '会议笔记';

  @override
  String get labelf3060ca2421f => '管理本机文件';

  @override
  String get labelff862e135e82 => '标记关键时刻';

  @override
  String get label0e52f6b9d025 => 'Markdown';

  @override
  String get label4c857c545b8a => '匹配的录音器';

  @override
  String get label8b8b8871bbfb => '会议';

  @override
  String get label9e6c24f51918 => '会议纪要';

  @override
  String get label8851aaa7d08c => '合并';

  @override
  String get labelc8627d844f1f => '合并录音';

  @override
  String get label56112ca16c30 => '合并录音标题';

  @override
  String get label6ecc3df6bffd => '移动';

  @override
  String get labelbd0b474a3bd3 => '在录音的选项菜单中，将录音移入此文件夹。';

  @override
  String get label91d631e150a3 => '移入文件夹';

  @override
  String get labelb250a454877d => '移入回收站';

  @override
  String get label6d090914f6d7 => '移入回收站？';

  @override
  String get label985698b7b5c4 => '我的文件';

  @override
  String get label5030ec983702 => '我的文件分类';

  @override
  String get label1901b64190f9 => '我的模板';

  @override
  String get label7bfab6c61f77 => '笔记';

  @override
  String get labeldcd1d5223f73 => '名称';

  @override
  String get labeled245bd55dfb => '在转写中为说话人命名后，即可按姓名筛选录音。';

  @override
  String get labele9e7f40a9bdd => '命名说话人';

  @override
  String get label561e624aff7c => '说话人姓名仅用于对应录音。';

  @override
  String get label3db65f8c2a7d => '导航';

  @override
  String get labeldb18382a249e => '新对话';

  @override
  String get labelcf28f49ec597 => '新建文件夹';

  @override
  String get labelbfc1adc316f2 => '新建文件夹或笔记';

  @override
  String get label1f054525307b => '新建子文件夹';

  @override
  String get labela6c731830aa4 => '新建摘要笔记';

  @override
  String get label30d87ec45259 => '新建模板';

  @override
  String get label079c45af4c2e => '新的未绑定录音器';

  @override
  String get labeldd00d3d3e9f7 => '下一步';

  @override
  String get label5a97dc7c7d1d => '暂无对话历史';

  @override
  String get labeld7e20271831b => '暂无文件';

  @override
  String get labeldc628c03998f => '暂无本机文件';

  @override
  String get label77161f8e007e => '暂无本机录音';

  @override
  String get labeleb82569d8230 => '未找到匹配内容。';

  @override
  String get labelaf10422f854c => '尚未添加笔记。';

  @override
  String get label5e2f7f4186ca => '暂无可选项。';

  @override
  String get label033f5cf82455 => '暂无录音';

  @override
  String get labela43619f32117 => '未找到结果';

  @override
  String get label46d5c181199b => '暂无历史版本';

  @override
  String get labelb346b410d2d9 => '暂无分享链接';

  @override
  String get labeledc4df618f81 => '此转写尚无说话人标签。';

  @override
  String get label330456ef9c44 => '未识别到语音';

  @override
  String get label506bbb53d801 => '暂无模板';

  @override
  String get labelff785ccc115e => '暂无即将到来的日程';

  @override
  String get label6cfd09061b65 => '回答未附可核验的来源，请对照录音核对。';

  @override
  String get labeld8da2c49df39 => '笔记';

  @override
  String get label92bb2996b9b2 => '笔记已复制';

  @override
  String get labele20e2be082f2 => '笔记选项';

  @override
  String get label788011833a5a => '通知';

  @override
  String get label5e97833a594a => '处理完成时通知我，需要 Android 通知权限。';

  @override
  String get labelf97da48734b6 => '本机文件';

  @override
  String get label842fc3a912a6 => '打开音频播放器';

  @override
  String get label4190c0c7ec72 => '打开文件';

  @override
  String get labelfb799b7fc5ce => '打开笔记 · 编辑与版本';

  @override
  String get label44a915faf3a9 => '打开原文件';

  @override
  String get label6e00f5d853ef => '打开录音';

  @override
  String get label3e74fe245f58 => '查看结果';

  @override
  String get labeldca1f6c209a2 => '在其他应用中打开文件，点击“分享”并选择 Teno。';

  @override
  String get labelbb09a1532cc1 => '原 16 位设备密钥';

  @override
  String get labelee9869fcea57 => '原始本机录音、设备密钥和云端文件会保留。';

  @override
  String get label89420fdb493e => '原稿';

  @override
  String get label0a30a815d67d => '页码';

  @override
  String get labele7cf3ef4f17c => '密码';

  @override
  String get label858e4ba7a29f => '暂停';

  @override
  String get labelbb6591385f67 => '暂停录音';

  @override
  String get label02457c055802 => '暂停传输';

  @override
  String get labelf4e08fefef74 => '个人资料';

  @override
  String get labela7c41425ec04 => '手机录音最多 54 分钟，导入音频文件最多 120 分钟 / 250 MiB。';

  @override
  String get labeld84eebada93e => '照片';

  @override
  String get label5e3147ab51e0 => '照片';

  @override
  String get labelcf4166250b80 => '纯文本';

  @override
  String get labela78afaff2fda => '播放 / 暂停';

  @override
  String get label12c3d3a920ad => '播放 / 暂停音频';

  @override
  String get label67e0ddff71f2 => '播放录音';

  @override
  String get labelafec2b22114c => '播放速度';

  @override
  String get label66962f72a088 => '偏好设置';

  @override
  String get labelf1af44ed881d => '正在生成转写与摘要';

  @override
  String get label1802b08513b6 => '正在生成回答…';

  @override
  String get label20581eb94b5f => '正在生成笔记';

  @override
  String get label0f454c73915f => '正在生成摘要';

  @override
  String get labelb44a7fc5628d => '正在生成转写';

  @override
  String get label37c43ad41939 => '仅供预览。录音结束后会处理完整音频。';

  @override
  String get label23333fe2d3d9 => '预览 · 处理后生成最终转写';

  @override
  String get label9348f5af2c55 => '历史版本和已有下一步内容会保留。';

  @override
  String get labelc63eb6720c6e => '私有';

  @override
  String get labelc8e3e92a62ec => '处理中';

  @override
  String get labela9e3bc208a09 => '处理与通知';

  @override
  String get label63e7cb980e55 => '处理失败，请重试。';

  @override
  String get labeld5fe69b8a1f3 => '处理通知';

  @override
  String get label35b901546886 => '正在处理录音';

  @override
  String get label75767813e884 => '等待上传';

  @override
  String get label5fa7aac5375c => '已完成';

  @override
  String get label451a35b8adb3 => '可生成摘要';

  @override
  String get label7f2d46393e85 => '回顾关键决定';

  @override
  String get labele0050e57eb70 => '正在接收并校验完整录音，原文件保留在录音器上。';

  @override
  String get label2ccfecbca101 => '最近对话';

  @override
  String get label228c84b5a56e => '搜索历史';

  @override
  String get label1e7cf8df9b6a => '最近使用';

  @override
  String get labelf7b07c386b9c => '重新连接录音器';

  @override
  String get label8343f2a64a3a => '重连已保存的录音器';

  @override
  String get label3941c85fa102 => '重连不会开始录音。蓝牙断开后，请先检查设备状态再开始新录音。';

  @override
  String get labela571db058621 => '使用手机录音';

  @override
  String get labelb984d066f603 => '录音器';

  @override
  String get labelb41c60449af7 => '录音器与文件';

  @override
  String get label80e8dd1a5a05 => '录音中';

  @override
  String get labelae19bed1f3b2 => '录音重点';

  @override
  String get labelaeb3eba8a655 => '录音笔记';

  @override
  String get label024bd21625b8 => '录音选项';

  @override
  String get labele7a814fbebf5 => '录音偏好';

  @override
  String get label65ac0c306d33 => '录音服务不可用';

  @override
  String get labela858dbd960d1 => '录音服务已验证 · 连接';

  @override
  String get labelcf4a89857ca6 => '录音标题';

  @override
  String get label2ef4c842e6e8 => '录音暂不可用';

  @override
  String get labelfd24f4315ebf => '使用 Teno 录音';

  @override
  String get label60c56d66a128 => '录音';

  @override
  String get label5ca7933473f1 => '录音和导入文件会自动保存在本机。';

  @override
  String get labelace48a7cb5b4 => '录音会保留在资料库中。';

  @override
  String get label889bdee49e27 => '刷新对话';

  @override
  String get label45b14a89f746 => '刷新设备状态';

  @override
  String get label1651031bf58d => '重新生成';

  @override
  String get label3064d79a295c => '重命名';

  @override
  String get label7249f19c9e4f => '重命名文件夹';

  @override
  String get label2ebcba962562 => '全部替换';

  @override
  String get label8382d317c1d5 => '替换为';

  @override
  String get labela76e13b98392 => '恢复';

  @override
  String get labeld640c7421da0 => '继续';

  @override
  String get label5939333e89a8 => '重试处理';

  @override
  String get labelc87dc5bbfea5 => '返回录音';

  @override
  String get label87e6d00bbf53 => '撤销';

  @override
  String get label3d3b295854fe => '撤销此链接？';

  @override
  String get labelf6f738d04392 => '已撤销';

  @override
  String get label55559604fc68 => '收藏或创建模板，也可以选择其他分类。';

  @override
  String get label4f4851e2cdef => '保存为笔记';

  @override
  String get label6d3f818d9f6a => '收藏常用模板，或创建自己的模板。';

  @override
  String get label20334a86c75a => '保存新版本';

  @override
  String get label59bfdd6b2306 => '通过手机分享菜单保存或分享。';

  @override
  String get label47f72a2f3e91 => '保存模板';

  @override
  String get label7ae75ed463cf => '已保存的副本 · 正在检查更新…';

  @override
  String get labelc9603da9e5ad => '已保存的副本 · 暂时无法检查更新';

  @override
  String get label75010cd58573 => '已保存在此浏览器';

  @override
  String get label4c03b51d6368 => '已保存在本机';

  @override
  String get label951db04b82b5 => '已保存的录音器 · 连接';

  @override
  String get labelf15ef1a2514d => '正在保存录音';

  @override
  String get labelcbe16e470ef0 => '正在保存到本机';

  @override
  String get label23e39291d613 => '正在保存…';

  @override
  String get label38d96da6e8b2 => '正在扫描…';

  @override
  String get label04b9835b977e => '搜索模板';

  @override
  String get label0ca59a709d65 => '搜索标题和转写内容。';

  @override
  String get label088f0ac49c96 => '搜索录音';

  @override
  String get label2a78025de6aa => '选择';

  @override
  String get labeld1156d07ca4e => '选择模板';

  @override
  String get labelb43ba3e02667 => '选择要合并的录音。';

  @override
  String get labelf9086318ef13 => '选择录音、笔记、文档或文件夹。';

  @override
  String get labelec075128ebd3 => '发送问题';

  @override
  String get label485ad1a4f6b7 => '区分说话人';

  @override
  String get labelaef7de28d529 => '服务器';

  @override
  String get label3e8fb11efc9e => '服务器设置';

  @override
  String get label29887a5ff984 => '分享';

  @override
  String get label63ff62289eca => '分享回答';

  @override
  String get label712a4823ccb9 => '分享链接';

  @override
  String get labelf40b09a5b798 => '分享录音';

  @override
  String get label44266fb49f67 => '通过链接分享';

  @override
  String get labele3c4b39d6d50 => '已分享';

  @override
  String get label2e3ac056d490 => '分享链接';

  @override
  String get label3dcf3d16dd02 => '分享到 Teno';

  @override
  String get labelbfd402b2f6f3 => '登录';

  @override
  String get label22e58a62e3f4 => '请登录文件所属账号，或检查本机存储。';

  @override
  String get label11aa3c02e39a => '请登录录音所属账号以访问本机文件。';

  @override
  String get label47e82476c5c4 => '登录你的 Teno 账号。';

  @override
  String get label48f0d3d397d4 => '退出登录';

  @override
  String get labelc1c084addfcc => '退出登录？';

  @override
  String get label8b9d3de8ae00 => '正在登录…';

  @override
  String get label722173bdafb0 => '排序与选择';

  @override
  String get label75b95987156e => '搜索结果排序';

  @override
  String get labelcaf85b0888d7 => '来源';

  @override
  String get labela9e0c7058512 => '说话人';

  @override
  String get label6d2a3d905d65 => '说话人标签';

  @override
  String get labelc92a7237efe6 => '说话人';

  @override
  String get label278f200e0954 => '围绕你的文件开启对话。';

  @override
  String get labelcae7d57bc067 => '停止';

  @override
  String get labelcfa16e25a1b7 => '停止跟随播放';

  @override
  String get label576b015da398 => '停止录音？';

  @override
  String get label1ff87776e254 => '停止上传';

  @override
  String get labela69c4dece144 => '存储';

  @override
  String get label87b46d07344a => '总结关键决定';

  @override
  String get label8e76a94ac832 => '摘要';

  @override
  String get label897f93c2a3b8 => '摘要要求';

  @override
  String get label69427a25853c => '摘要语言';

  @override
  String get label7530b89a4c88 => '摘要模板';

  @override
  String get label062bcea801e1 => '摘要暂不可用';

  @override
  String get label0d681ad655bb => '摘要版本';

  @override
  String get labele2d55694b6a7 => '支持的文件';

  @override
  String get label16d7372e3162 => '切换到“整理稿”后可编辑，原稿保持不变。';

  @override
  String get label5f905992d185 => '传输到 Teno App';

  @override
  String get label7b905ed0eaf2 => '模板名称';

  @override
  String get label1ad5d815ceef => '模板选项';

  @override
  String get label56b564b75c7f => '模板';

  @override
  String get label1e43824cfa40 => 'Teno Web 体验版';

  @override
  String get label971dc8d18395 => 'Teno 账号';

  @override
  String get label2504d9c7417d => '操作未完成，请重试。';

  @override
  String get label0852dd932048 => '回答生成失败。';

  @override
  String get label1074f8d0c278 => '云端内容会保留在资料库。';

  @override
  String get labelef525ba5f521 => '云端录音会保留在资料库。';

  @override
  String get labelc15e0ed239f9 => '完整音频会保存在本机。';

  @override
  String get label9fedf65e0ac5 => '仍可播放完整音频。';

  @override
  String get labelbc9c04e2af0b => '完整文件会在保存和上传前校验，原文件保留在录音器上。';

  @override
  String get labeld87528954e3a => '完整录音将保存到本机，并按你的云端处理偏好操作。';

  @override
  String get label8f16804b7f33 => '当前笔记已显示在此页。';

  @override
  String get label5a6ad55a1421 => '来源转写已更改，此笔记保留生成时对应的版本。';

  @override
  String get label785bd7747acd => '此摘要生成后，转写内容已有变更。';

  @override
  String get labelf033a57053af => '转写已更改，此笔记保留原有版本。';

  @override
  String get labelefb52e7172b7 => '主题';

  @override
  String get label281a1ea9ebc2 => '回答耗时较长，可刷新对话检查进度。';

  @override
  String get label663517e589cf => '此文件尚未上传，本机副本将被永久删除。';

  @override
  String get labelc29cd21b0ce4 => '此操作会永久删除云端录音及其处理结果。';

  @override
  String get label3c12c196ecfa => '此录音尚未上传，本机音频将被永久删除。';

  @override
  String get labeld5f64f34a299 => '此录音已不可用。';

  @override
  String get labelb519667d4c17 => '仅从 Teno 删除此日程，手机日历保持不变。';

  @override
  String get labelec2d8412977b => '删除所选云端内容及其分享链接，本机副本会保留。';

  @override
  String get label755f099dbf49 => '时间戳';

  @override
  String get label7e8cd2056da7 => '标题';

  @override
  String get label2b065c7c9ce4 => '今天';

  @override
  String get labelea93d6a262ec => '工具';

  @override
  String get labelfe69a43d8568 => '重新转写';

  @override
  String get label9ee39146dee1 => '重新转写？';

  @override
  String get label721164f0dc70 => '转写';

  @override
  String get label4a2f872776b1 => '转写操作';

  @override
  String get label2eeff6f159ed => '转写摘录';

  @override
  String get label441836b87229 => '正在生成转写';

  @override
  String get labelc304d04ca0b6 => '转写版本';

  @override
  String get label8bc7ce62eec1 => '转写与摘要';

  @override
  String get labelc560122ac470 => '回收站';

  @override
  String get label52a78027bdd9 => '回收站为空';

  @override
  String get labelaa877d97e3f2 => '裁剪音频';

  @override
  String get labele38240ff7d06 => '裁剪范围 · 起止秒数用逗号分隔';

  @override
  String get labele54a1a0afd40 => '尝试其他词语。';

  @override
  String get labelb4084a52d9d2 => '尝试其他词语，或调整筛选条件。';

  @override
  String get labelbaaddf70fb5d => '类型';

  @override
  String get label849a11b7a0fb => '输入关键想法';

  @override
  String get label63e39c39bfbb => '输入笔记';

  @override
  String get label325ffdb1396d => '未知设备 · 验证录音服务';

  @override
  String get labelf59ab8d1331b => '未命名';

  @override
  String get labele93736573a33 => '未命名笔记';

  @override
  String get label567fb2d64a3d => '未命名录音';

  @override
  String get labelc26ea11155cf => '上传并处理';

  @override
  String get labelaedad2135947 => '上传需要处理';

  @override
  String get labeld541bdf9758b => '上传已保存文件';

  @override
  String get label8b898ca34ce7 => '上传中';

  @override
  String get label65189a29b993 => '正在上传，完成前请保持此标签页打开。';

  @override
  String get labelb16a23ba57f3 => '使用原密钥';

  @override
  String get label82dbedf99ae9 => '通过菜单连接日历或添加日程。';

  @override
  String get label1a439ee577c7 => '使用此模板';

  @override
  String get label467e685ec21a =>
      '使用现有 Teno 账号。资料库、转写、摘要、模板和 Ask 与 App 共用云端数据。';

  @override
  String get labeleb4b0ba0995a => '使用手机屏幕锁验证后打开 Teno。';

  @override
  String get labele3b89e9d33f8 => '用户名';

  @override
  String get labeldd167905de0d => '版本';

  @override
  String get labela6df11e706c5 => '版本历史';

  @override
  String get label6ee818aa2de3 => '查看来源';

  @override
  String get label8748f23993a8 => '语音输入';

  @override
  String get label9e320fd47505 => '等待录音器';

  @override
  String get labelcf7ca0c9fd5d => '等待上传';

  @override
  String get labelcaf8ca93250b => '接下来需要做什么？';

  @override
  String get labelee3986c25932 => '有哪些事情需要跟进？';

  @override
  String get label7b3091d59ac7 => '你想了解什么？';

  @override
  String get label87bb59ba2f92 => '工作空间';

  @override
  String get label28fbf97242b1 => '写下你的笔记…';

  @override
  String get labelfe1bb9b9b4d7 => '你可以离开此页，处理会继续进行。';

  @override
  String get label42dcdde2fdda => '你可以离开此页，后台会继续处理。';

  @override
  String get label69a45f93d227 => '之后可以从回收站恢复此云端录音。';

  @override
  String get label99bff501c410 => '之后可以从回收站恢复此录音。';

  @override
  String get label11ae56a716fc => '仍可播放音频。';

  @override
  String get labelf20283e2f772 => '内容简报';

  @override
  String get label066bb7662174 => '笔记生成后，会在这里显示简报。';

  @override
  String get labelaa9ebfad71c7 => '使用现有 Teno 账号';

  @override
  String get label55576676783c => '你的笔记';

  @override
  String get label2fb2d67edf83 => '问题已保存，可稍后重试。';

  @override
  String get label5b8980b8296a => '你的录音器';

  @override
  String get labelc390405502f1 => '录音和导入文件会自动保存在这里。';

  @override
  String get labelae0ea9dc7f8c => '从这里开始记录';

  @override
  String get labelbc183962239b => '你的模板';

  @override
  String get label0ad1dcc94259 => '完整音频始终保存在本机。设置按此设备上的账号保存。';

  @override
  String get label200d05914172 =>
      'Android 可能延迟后台上传与完成通知。重新打开 Teno 可继续处理。实时文字仅供预览，最终结果使用完整录音。';

  @override
  String get label5098dcb4379e =>
      '音视频：120 分钟 / 250 MiB。图片：20 MB。文档：15 MB。文本：2 MB。日历：1 MiB。请使用未加密文档。';

  @override
  String get label738e03c827d3 =>
      '音视频：120 分钟 / 250 MiB。PNG/JPEG 图片：20 MB。PDF、Word、PowerPoint、MSG 文档：15 MB。文本/Markdown：2 MB。请使用未加密文档。';

  @override
  String get label938be793bada =>
      '所选文件会按原账号保存在此浏览器中以便重试。浏览器存储可能被清理或回收，请保留原文件。重新登录后可继续中断的上传。';

  @override
  String get labelc85f64f70b34 => '概览、要点与下一步';

  @override
  String get labelc4e33bbe61e6 => '切换界面语言不会改变录音或生成内容。';

  @override
  String get label15f98a3794f0 => '让每一次对话，\n都清晰可见。';

  @override
  String get labelf40d7f51f69e => '周一';

  @override
  String get labeld1eb39b09bf5 => '周二';

  @override
  String get label58339f45df96 => '周三';

  @override
  String get label7da11212ed34 => '周四';

  @override
  String get label66dab40cea1d => '周五';

  @override
  String get labelfdeb71b569e0 => '周六';

  @override
  String get labeldb18f17fe532 => '周日';

  @override
  String get label5c5db120cb11 => '1月';

  @override
  String get labelcaf71b3f582d => '2月';

  @override
  String get labelb4b7d3818dbf => '3月';

  @override
  String get label617531b4fec3 => '4月';

  @override
  String get label8c78fe5b9936 => '5月';

  @override
  String get labelb27fd46ed1b6 => '6月';

  @override
  String get labelc43f56b9807e => '7月';

  @override
  String get label41e1d82aa990 => '8月';

  @override
  String get label451e2b719061 => '9月';

  @override
  String get label6877e8494c3a => '10月';

  @override
  String get label3e630d2964a0 => '11月';

  @override
  String get labelf2a0cfbcf191 => '12月';

  @override
  String get labeld98eb49ceb4b => 'Teno · 正在保存录音';

  @override
  String get label71469cab82c6 => 'Teno · 录音已暂停';

  @override
  String get label331d2129ed6b => 'Teno · 录音中';

  @override
  String get label145ee0765c43 => '音频保存在本机。';

  @override
  String get label6be804aeece9 => '停止并保存';

  @override
  String get label57bb71e63419 => '上传与处理';

  @override
  String get label4d1e89c3f939 => '录音器连接';

  @override
  String get label1fe47a729aaf => 'Teno · 录音器';

  @override
  String get labelc2bc6d5282a7 => 'Teno · 正在同步录音';

  @override
  String get labeld14b24f9ebe0 => 'Teno · 提醒';

  @override
  String get label3701e28787a3 => '说出你的问题';

  @override
  String get label24cd990fcc96 => '最多 60 秒，发送前可以编辑文字。';

  @override
  String get label3cfcdc5d210b => '从 Teno 导出';

  @override
  String get label8ab78c95bb63 => '从 Teno 分享';

  @override
  String get label60baea44888e => '处理中 · 本机副本已保留';

  @override
  String get labelf79ec89e7d95 => '上传已暂停 · 本机副本已保留';

  @override
  String get label0303e1824670 => '未连接';

  @override
  String get label0b4bb3eed1bb => '尚未收到';

  @override
  String get label9c1f7ff256de => '录音器服务';

  @override
  String get labelb18237558cf3 => '录音器正在录音';

  @override
  String get labela4348acc6d9c => '录音已暂停';

  @override
  String get label02acf8170c9a => '正在通过蓝牙接收音频';

  @override
  String get label570d8b1483dd => '已保存在录音器 · 正在同步到本机';

  @override
  String get label944daea70213 => '正在等待录音器完成保存…';

  @override
  String get labelb18eeb0d43f6 => '兼容扫描 · 15 秒';

  @override
  String get labele2d7f6d7f18b => '正在扫描 · 请保持录音器可连接';

  @override
  String get label15fd3168e6c2 => '未找到录音器。请唤醒设备并关闭其他录音器应用后重试。';

  @override
  String get labelabad6f3dc147 => '扫描完成，请验证录音服务后连接。';

  @override
  String get label196574e3aa9c => '已断开。请检查录音器，设备可能仍在录音。';

  @override
  String get labela610dc54b358 => '同步已暂停，原文件保留在录音器上。重连后可重试。';

  @override
  String get labeleec2b22a86dc => '设备密钥未被接受。请输入原 16 位密钥，重置前请查看录音器帮助。';

  @override
  String get labelcf2759aff016 => '未获得所需权限。请在 Android 设置中开启后使用此功能。';

  @override
  String get labelfc25221a1fc1 => '请先完成当前权限请求。';

  @override
  String get labelca44e25205d6 => '请在 Android 设置中允许麦克风权限。';

  @override
  String get label533f1648108c => '尚未收到录音器音频';

  @override
  String get label2a0b3310ed0f => '实时预览已关闭';

  @override
  String get labeld403c686f6a1 => '正在连接';

  @override
  String get label22965568d22a => '已连接';

  @override
  String get label04dfac3671b4 => '已断开';

  @override
  String get label7971dd752669 => '提醒';

  @override
  String get fullMeetingNotes => '完整会议笔记';

  @override
  String fullNoteVersion(String version) {
    return '完整笔记 · v$version';
  }

  @override
  String get label548dc526803d => '扫描录音器';

  @override
  String get label2d56922b543d => '不限文件夹';

  @override
  String get labelb05fc1fe6984 => '不限类型';

  @override
  String get label73843394f5ee => '不限说话人';

  @override
  String get label0951734d8ac4 => '整理稿';

  @override
  String otherDeviceCount(int count) {
    return '其他蓝牙设备（$count）';
  }

  @override
  String get label7dcd94452308 => '分享的是固定版本。可以在“设置 → 分享链接”中撤销。';

  @override
  String get label401584c4ad5b => '复制转写';

  @override
  String get labele58a1a86879f => '导出文件';

  @override
  String get label758ba0c08150 => '转写已复制';

  @override
  String get label8876eaf42b3b => '打开已有转写，不会重新生成笔记。';

  @override
  String dayCount(int count) {
    return '$count 天';
  }

  @override
  String get label0c00c2a6d16e => '上传后，此手机仍保留完整副本。';

  @override
  String get labelc8e9021fd812 => '将使用完整音频生成新的转写版本。';

  @override
  String get label1118a899f7f2 => 'Teno 设备密钥';

  @override
  String get label86f468a6b1d9 => '解锁后可查看录音设备的绑定密钥。';

  @override
  String get labeled7d0390e6c9 => '请妥善保管此密钥。在其他手机连接此录音设备时需要使用。';

  @override
  String get label20bb8fece4b5 => '分享 Teno 笔记';

  @override
  String get labeldde65e3126c3 => '保存密钥前，请先验证录音设备服务。';

  @override
  String get labelbcf0cd2bc357 => '请完成录音和传输后再切换账号。';

  @override
  String get labelb8d5ef9344ff => '请先完成当前录音。';

  @override
  String get label1f45e77f2c0c => '请先完成手机录音。';

  @override
  String get labelc43a281ad04f => '本机录音无效。';

  @override
  String get labelfc576d907ff7 => '无法开始录音，请打开应用重试。';

  @override
  String get label2bd2ab92015b => '录音笔记过长。';

  @override
  String get labelaf8da0a68f14 => '请登录此录音所属账号。';

  @override
  String get label7fe5b32b587a => '请先登录 Teno 账号。';

  @override
  String get label2d211ecaebe2 => '请先退出当前账号。';

  @override
  String get labelc161ed9c9526 => '当前没有进行中的手机录音。';

  @override
  String get label7afc8612d3d2 => '此录音设备已有保存的密钥。';

  @override
  String get label27d81c15395f => '当前服务不支持此操作。';

  @override
  String get label6dd96f6320f1 => '请等待当前录音或上传完成。';

  @override
  String get label268703d4af88 => '账号已切换，请重新导入文件。';

  @override
  String get labelaf4e0f09019e => '账号已切换，请重新打开导出。';

  @override
  String get label2ddae4d82d4c => '请选择不超过 120 分钟的可播放音频。';

  @override
  String get label1a0c74b79fc2 => '请先完成当前设备密钥操作。';

  @override
  String get label2395f9d173b3 => '请先完成当前导入。';

  @override
  String get label419205d06a9d => '录音无效。';

  @override
  String get labele5a17d74835d => '尚未保存设备密钥。';

  @override
  String get label6452bb49b9fd => '播放请求已改变，请重试。';

  @override
  String get label1d00f99f5e44 => '屏幕锁验证不可用。';

  @override
  String get label5fdfb782b25b => '请先设置手机屏幕锁，再查看设备密钥。';

  @override
  String get label6977460770a2 => '支持 WAV、MP3、M4A、MP4 和 OGG 格式。';

  @override
  String get label65d0add78333 => '导入大小上限为 250 MiB。';

  @override
  String get label686dfdbc0bd6 => '所选文件不可用。';

  @override
  String get label4eabe69bda69 => '无法播放此音频。';

  @override
  String get labela9b9f6f9c8bb => '不支持此导出格式。';

  @override
  String get label1ac024f120c6 => '不支持此播放速度。';

  @override
  String get labeld642f9d8fbbd => '导出期间账号已切换。';

  @override
  String get labela69f32f2be19 => '导入期间账号已切换。';

  @override
  String get labelaf589e0ed460 => '语音输入期间账号已切换。';

  @override
  String get label82cab6a7cf93 => '请选择已授权读取的共享文件。';

  @override
  String get label4780fd8ca280 => '请选择支持的音频、视频、文档或图片文件。';

  @override
  String get label69f231493a92 => '请选择不超过 2500 万像素的有效图片。';

  @override
  String get labeldfd6f617b710 => '请选择不超过 120 分钟的音频或视频。';

  @override
  String get label78bf8ff7bab7 => '使用语音输入前，请先结束手机录音。';

  @override
  String get labele10607ef7236 => '每次最多导入 20 个文件。';

  @override
  String get labelfaedf3084288 => '导出请求无效。';

  @override
  String get label412eadfa55af => '待导入项目无效。';

  @override
  String get label3249da300236 => '启用应用锁前，请在 Android 设置中设置屏幕锁。';

  @override
  String get labeld0bc2276463c => '每次最多分享 20 个文件。';

  @override
  String get labelcdbfee510021 => '本机副本已丢失，请重新导入文件。';

  @override
  String get label42eb27c3baf6 => '所选文件为空。';

  @override
  String get label6578f2c3deff => '共享文件不可用。';

  @override
  String get label3eee87dc352b => '分享内容中没有文件。';

  @override
  String get label31efa9c0d5f1 => '此文件超过导入大小上限。';

  @override
  String get label3a5ad967765d => '此文件中没有支持的音轨。';

  @override
  String get label1bb4f67fef3a => '已取消解锁。';

  @override
  String get labela69fc6732df7 => '当前 Android 版本不支持此操作。';

  @override
  String get labele5c81a03c8e4 => '未找到有效音频文件';

  @override
  String get label8957795f2687 => '请登录录音所属账号。';

  @override
  String get labelc27cda07904f => '本机录音不可用。';

  @override
  String get label7160d98ed12a => '正在停止上传，请稍后再退出账号。';

  @override
  String get label6e403d1365f7 => '音频已保存，但详情更新失败。';

  @override
  String get labeld1497761ce3d => '麦克风已中断，已录制的音频已保留。';

  @override
  String get labelfb7fabb3f59b => '请先登录再录音';

  @override
  String get label86a0a120d000 => '已达到 54 分钟录音上限，音频已保存。';

  @override
  String get label6aacf8f7a4f4 => '无法打开麦克风';

  @override
  String get labelf77d844bd3e6 => 'Android 请求蓝牙配对，请取消提示并导出诊断。蓝牙配对与设备密钥是两回事。';

  @override
  String get labelb4abac09ddaa => '蓝牙不可用';

  @override
  String get label2696acc675bb => '蓝牙扫描不可用';

  @override
  String get label12ccdafe98af => '请先连接并授权录音设备';

  @override
  String get label881358b23a3e => '正在解码音频…';

  @override
  String get label60be0d723450 => '无法开始发现设备，请重试。';

  @override
  String get labele6de9857d9de => '设备状态未知，请先刷新。';

  @override
  String get label9a83d411be97 => '请断开当前设备或等待验证完成';

  @override
  String get labele3612e46803e => '文件列表不完整，请重新加载。';

  @override
  String get label624978a9fdb9 => '文件已接收，正在校验和解码音频…';

  @override
  String get label6e10b5d9ac7c => '请先完成或取消当前传输';

  @override
  String get labelc84c53e325b9 => '文件夹列表不完整，请刷新。';

  @override
  String get label1d6fa934a135 => '蓝牙地址无效';

  @override
  String get label73f3b91129b4 => '手机空间不足，无法接收和解码此文件';

  @override
  String get labela67fbae8b37e => '录音设备忙，请等待当前操作完成。';

  @override
  String get label56293b946edb => '尚未确认录音状态，请刷新设备状态。';

  @override
  String get label582e2241c5e0 => '请刷新设备文件列表';

  @override
  String get label6de22cdd3fbe => '连接前请先保存设备密钥';

  @override
  String get label3d0eedf458fb => '同步到此手机前请先登录。';

  @override
  String get label4898fd2ce8a9 => '请先登录。导入录音会保存到此手机的对应账号下。';

  @override
  String get label8835e8dff9c4 => '登录后可使用实时转写。';

  @override
  String get labeld1ded7701d16 => '请先停止录音并刷新设备状态';

  @override
  String get labele915c9021cf0 => '账号已切换。原文件已保留，未添加到其他账号。';

  @override
  String get labeld39fe5ae8670 => '上一份转写正在完成，请稍后重试。';

  @override
  String get labeld081d82e7bac => '请打开蓝牙';

  @override
  String get labelbf84d4f787ce => '请先打开蓝牙';

  @override
  String get labeld7cf4941b136 => '请等待解码后的文件保存完成再断开连接';

  @override
  String get label3380d425195b => '网络请求失败，请检查网络后重试。';

  @override
  String get label1b144c8c7d14 => '登录已过期，请重新登录。';

  @override
  String get label1d1152d6d52f => '你没有访问此内容的权限。';

  @override
  String get label197c299e08a2 => '此内容已不可用。';

  @override
  String get label5063fc19cf22 => '请求过于频繁，请稍后重试。';

  @override
  String get labelea44638d3340 => '服务暂时不可用，请稍后重试。';

  @override
  String versionLabel(String version) {
    return '版本 $version';
  }

  @override
  String speakerLabel(String name) {
    return '说话人 $name';
  }

  @override
  String savedVersionDate(String date) {
    return '已保存版本 · $date';
  }

  @override
  String get labelb17d3954b0f0 => '账号已切换，请登录后重试。';

  @override
  String get label715d2af9f81b => '无法加载音频，请重试播放。';

  @override
  String get labelf7c4df5ebfc0 => '浏览器存储不可用，请允许此网站保存数据后重试。';

  @override
  String get labelcfa0dfffb662 => '请选择支持的音频、视频、文档或 PNG/JPEG 图片。';

  @override
  String get label1b1aff5e5100 => '每次最多选择 20 个文件。';

  @override
  String get label033eedd28183 => '请关闭其他 Teno 标签页后重试。';

  @override
  String get label450f7807e5e7 => '无法在此浏览器保存文件，请释放存储空间后重试。';

  @override
  String get label7f5bff4d3e6d => '当前账号无法访问此文件。';

  @override
  String get labelbe125b0e02ff => '界面语言无效。';

  @override
  String get label42ff5192c1e3 => '此录音已不可用。';

  @override
  String get label4776d0f30a16 => '已取消登录。';

  @override
  String get labeld213c1d485d4 => '删除浏览器副本前，请先停止上传。';

  @override
  String get label3ee0417ca776 => 'Web 体验版暂不支持此操作。';

  @override
  String get label05fa01dff97b => '此浏览器无法播放该音频。';

  @override
  String get label12bfad5e9bb0 => '另一标签页正在上传此文件。';

  @override
  String get label009a19b41a91 => '此请求不是有效的 Teno 请求。';

  @override
  String get labelc691c2b42bd2 => '上传结果不完整，请重试。';

  @override
  String get label6122f155474f => '上传或请求已停止，可稍后重试。';

  @override
  String get label8c7103817ec7 => '连接已中断，请检查网络后重试。';

  @override
  String get loginInvalidCredentials => '用户名或密码不正确，请检查 Teno 账号后重试。';

  @override
  String get autoJwdHeading => '正在连接 JWD 录音器';

  @override
  String get autoJwdProgress => '正在自动查找、核验并连接设备。';

  @override
  String get autoJwdCancel => '取消连接';

  @override
  String get autoJwdRetry => '重试连接';

  @override
  String get autoJwdRestore => '恢复原设备码';

  @override
  String get autoJwdSearching => '正在查找你的 JWD 录音器';

  @override
  String get autoJwdVerifying => '正在核验录音器协议';

  @override
  String get autoJwdConnecting => '正在自动连接';

  @override
  String get autoJwdNoDevice => '未找到 JWD 录音器，请唤醒设备后重试。';

  @override
  String get autoJwdLastMissing => '上次连接的录音器暂不可用，请唤醒设备后重试。';

  @override
  String get autoJwdKeyRejected => '设备码未被接受，请使用原设备码。录音器未被重置。';

  @override
  String get autoJwdSaveCode => '无法保存设备码，请重新连接。';

  @override
  String get autoJwdAuth => '正在验证录音卡授权';

  @override
  String get autoJwdChannels => '设备通道不符合 JWD 协议。';

  @override
  String get noteTemplate => '笔记模板';

  @override
  String get recorderVerifyingCode => '已连接，正在验证设备码…';

  @override
  String get recorderCodeTimeout => '15 秒内未收到设备码验证回复，请重试连接。';

  @override
  String get localRecorderVerified => '已连接到本机 · 设备码验证成功';

  @override
  String get registerCurrentRecorder => '登记到我的录音卡';

  @override
  String get optionalIdentityTimeout => '录音卡未返回硬件标识，仍可正常录音和同步。';

  @override
  String get defaultNoteTemplate => '默认笔记模板';

  @override
  String get templateAccountDefault => '账号默认模板';

  @override
  String get templateGeneral => '通用笔记';

  @override
  String get templateInterview => '访谈';

  @override
  String get templateLecture => '课堂';

  @override
  String get templateInspiration => '灵感';

  @override
  String get templateActions => '待办';

  @override
  String get templateBrief => '简短概览';

  @override
  String get templateCustom => '自建模板';

  @override
  String get templateAnother => '按另一模板生成新笔记';

  @override
  String get templateProcessing => '处理中使用已选模板。更换模板将生成另一份笔记。';

  @override
  String get templateSaved => '已保存录音与模板';

  @override
  String get askSelectedNote => '针对当前笔记提问';

  @override
  String useSourceCount(int count) {
    return '使用 $count 个来源';
  }

  @override
  String importIntoAccount(String account) {
    return '导入到账号 $account';
  }

  @override
  String accountName(String account) {
    return '账号：$account';
  }

  @override
  String importedCalendarEvents(int count) {
    return '已导入 $count 个日历事项';
  }

  @override
  String linkExpires(String date) {
    return '到期时间：$date';
  }

  @override
  String localStorageUsage(String size, int count) {
    return '$size MiB · $count 个文件';
  }

  @override
  String itemCount(int count) {
    return '$count 项';
  }

  @override
  String resultCount(int count) {
    return '$count 个结果';
  }

  @override
  String pageNumber(String page) {
    return '第 $page 页';
  }

  @override
  String matchedPage(String page) {
    return '第 $page 页 · 匹配';
  }

  @override
  String sourceTimestamp(String time) {
    return '来源 · $time';
  }

  @override
  String get signInRequired => '请先登录。';

  @override
  String get generalTemplateExplanation => '整理对话概览、要点和下一步。';

  @override
  String get recorderConfirmationHelp =>
      '暂停、继续和停止操作需等待录音器确认。蓝牙断开不会停止录音，请先检查设备再重试。';

  @override
  String get iosBackgroundHelp =>
      'iPhone 后台活动受 iOS 系统规则限制。强制退出后，请重新打开 Teno 以继续队列任务。';

  @override
  String get contextDocument => '文档';

  @override
  String get noSpeechSaved => '未检测到语音，音频已保留。';

  @override
  String get recordingFileType => '录音';

  @override
  String get saveInterfaceLanguageFailed => '无法保存界面语言，请重试。';

  @override
  String get postRecordingTranscription => '录音保存并上传后开始转写，遵循云处理设置。';

  @override
  String get backgroundPostRecording =>
      'Android 可能延迟后台上传和完成通知。重新打开 Teno 可继续处理，转写使用保存后的录音。';

  @override
  String get iteration082Label0 => '输出语言';

  @override
  String get iteration082Label1 => '跟随界面';

  @override
  String get iteration082Label2 => '本次模板';

  @override
  String get iteration082Label3 => '本次生成选项';

  @override
  String get iteration082Label4 => '仅作用于本次资料，已有笔记保持不变。';

  @override
  String get iteration082Label5 => '生成笔记';

  @override
  String get iteration082Label6 => '当前记录';

  @override
  String get iteration082Label7 => '所选文件夹';

  @override
  String get iteration082Label8 => '所选资料';

  @override
  String get iteration082Label9 => '我的全部资料';

  @override
  String get iteration082Label10 => '正在准备个人检索，不会重新生成已有资料。';

  @override
  String get iteration082Label11 => '保存日期';

  @override
  String get iteration082Label12 => '版本更新';

  @override
  String get iteration082Label13 => '来源已不可用';

  @override
  String get iteration082Label14 => '示例原文';

  @override
  String get iteration082Label15 => '示例结果';

  @override
  String get iteration082Label16 => '已保存在录音卡';

  @override
  String get iteration082Label17 => '正在同步到手机';

  @override
  String get iteration082Label19 => '转写中';

  @override
  String get iteration082Label20 => '生成纪要';

  @override
  String get iteration082Label21 => '提取文字';

  @override
  String get iteration082Label22 => '准备音频';

  @override
  String get iteration082Label23 => '完成';

  @override
  String get iteration082Label24 => '尚未转写';

  @override
  String get iteration082Label25 => '尚未生成纪要';

  @override
  String get iteration082Label26 => '尚未提取文字';

  @override
  String get iteration082Label27 => '仅本机保存';

  @override
  String get iteration082Label29 => '等待网络连接';

  @override
  String get iteration082Label30 => '云处理已关闭';

  @override
  String get iteration082Label31 => '登录后继续处理';

  @override
  String get iteration082Label32 => '等待服务处理';

  @override
  String get iteration082Label33 => '等待重试';

  @override
  String get iteration082Label34 => '尚未开始';

  @override
  String get iteration082Label35 => '未检测到语音，音频已保留';

  @override
  String get iteration082Label36 => '部分笔记内容待核实';

  @override
  String get iteration082Label37 => '清理稿处理失败，原始转写已保留';

  @override
  String get iteration082Label38 => '上次确认的状态，等待刷新';

  @override
  String get iteration082Label39 => '已保留内容';

  @override
  String get iteration082Label40 => '原文件';

  @override
  String get iteration082Label41 => '云端音频';

  @override
  String get iteration082Label42 => '云端文件';

  @override
  String get iteration082Label43 => '已提取文字';

  @override
  String get iteration082Label44 => '已保存笔记';

  @override
  String get iteration082Label45 => '重试此步骤';

  @override
  String get iteration082Label46 => '此步骤处理失败';

  @override
  String get iteration082Label47 => '本次任务已固定模板及输出语言。';

  @override
  String get iteration082Label48 => '新笔记默认跟随界面语言；处理前可仅修改本次输出语言。';

  @override
  String get iteration082Label49 => '录音已保存';

  @override
  String get iteration082Label50 => '正在同步';

  @override
  String get iteration082Label51 => '生成纪要';

  @override
  String get iteration082Label52 => '尚未发起纪要生成';

  @override
  String get iteration082Label53 => '尚未发起转写';

  @override
  String get iteration082Label54 => '尚未提取文字';

  @override
  String get iteration082Label55 => '正在查询处理状态';

  @override
  String get iteration082Label56 => '网络不可用';

  @override
  String get iteration082Label57 => '云处理已关闭 · 仅本机保存';

  @override
  String get iteration082Label58 => '需要登录后上传';

  @override
  String get iteration082Label59 => '服务排队中';

  @override
  String get iteration082Label61 => '显示上次确认的状态，尚未刷新。';

  @override
  String get iteration082Label62 => '云端原文件已保留';

  @override
  String get iteration082Label63 => '转写已保留';

  @override
  String get iteration082Label64 => '提取文字已保留';

  @override
  String get iteration082Label65 => '已有笔记已保留';

  @override
  String get iteration082Label66 => '部分内容待核实，请查看笔记中的标记。';

  @override
  String get iteration082Label67 => '清理稿处理失败，原始转写已保留。';

  @override
  String get iteration082Label68 => '重试纪要生成';

  @override
  String get iteration082Label69 => '新笔记默认跟随界面语言；处理前可仅修改本次输出语言。';

  @override
  String get iteration082Text09fef5d8 => '失败';

  @override
  String get recorderAutomaticSyncPreparing => '正在准备同步录音';

  @override
  String get recordingAutomaticCloudHelp =>
      '录音停止后，文件会自动同步到手机。开启云处理后会上传并转写、生成纪要。';

  @override
  String get recorderSyncWaitForStop => '请等待录音器停止录音后同步。';

  @override
  String get mcpConnections => 'Codex 连接';

  @override
  String get mcpIntroduction => '让 Codex 读取你选择的录音和笔记。每个连接固定保存一份快照，只有手动更新后才改变。';

  @override
  String get mcpCreateConnection => '创建连接';

  @override
  String get mcpActive => '连接有效';

  @override
  String get mcpPaused => '连接已暂停';

  @override
  String get mcpRevoked => '连接已撤销';

  @override
  String get mcpSnapshot => '快照';

  @override
  String get mcpConnect => '连接 Codex';

  @override
  String get mcpSelectionHelp => '选择已保存的转写文字和笔记，不包含音频及未选择的附件。';

  @override
  String get mcpName => '连接名称';

  @override
  String get mcpIncludeSource => '包含这份笔记所依据的原文版本';

  @override
  String get mcpExpiry => '连接有效期';

  @override
  String get mcpUntilRevoked => '持续到撤销';

  @override
  String get mcpSevenDays => '7 天';

  @override
  String get mcpThirtyDays => '30 天';

  @override
  String get mcpReview => '核对所选内容';

  @override
  String get mcpExactContent => '完成授权后，Codex 将读取以下内容及版本。';

  @override
  String get mcpCreateLink => '创建 MCP 链接';

  @override
  String get mcpRevokeNotice => '撤销可阻止后续读取，但无法收回 Codex 已读取的内容。';

  @override
  String get mcpDefaultName => '所选个人资料';

  @override
  String get mcpSourceRevision => '原文版本';

  @override
  String get mcpSavedOn => '保存日期';

  @override
  String get mcpSourceRevoked => '此来源授权已撤销';

  @override
  String get mcpUpdateQuestion => '更新连接快照？';

  @override
  String get mcpUpdateNotice => 'Codex 下次读取时将使用以下版本。外部已有会话仍保留之前读取的内容。';

  @override
  String get mcpUpdate => '更新内容';

  @override
  String get mcpRevokeQuestion => '撤销此连接？';

  @override
  String get mcpConnection => 'Codex 连接';

  @override
  String get mcpLastRead => '最近读取';

  @override
  String get mcpCopyLink => '复制 MCP 链接';

  @override
  String get mcpCodexSetup =>
      '在 Codex 中打开设置 → MCP 服务器，添加此地址，再使用创建连接的 Teno 账号登录授权。';

  @override
  String get mcpFrozenHelp => '当前内容已固定。后续编辑只有在点击“更新内容”后才会同步给此连接。';

  @override
  String get mcpOpenCitation => '查看引用段落';

  @override
  String get mcpPause => '暂停连接';

  @override
  String get mcpResume => '恢复连接';

  @override
  String get mcpRevoke => '撤销连接';

  @override
  String get mcpSnapshotText => '快照正文';

  @override
  String get mcpTextUnavailable => '所选录音尚未完成转写。';

  @override
  String get mcpSourceUnavailable => '所选原文版本不可用。';

  @override
  String get mcpEmptyNote => '所选笔记还没有保存的正文。';

  @override
  String get mcpVersionChanged => '所选内容已变化，请重新核对。';

  @override
  String get mcpRestored => '恢复的资料需要创建新连接后重新授权。';

  @override
  String get mcpNoSourceVersion => '这份笔记没有可用的对应原文版本。';

  @override
  String get mcpSnapshotChanged => '此连接已更新，请重新打开当前快照。';

  @override
  String get mcpUnavailable => '此连接已过期、暂停或撤销。';

  @override
  String get recorderOwnership000 => '待登记';

  @override
  String get recorderOwnership001 => '等待接收方';

  @override
  String get recorderOwnership002 => '确认接收方';

  @override
  String get recorderOwnership003 => '等待设备验证';

  @override
  String get recorderOwnership004 => '设备验证待完成';

  @override
  String get recorderOwnership005 => '录音卡操作已完成';

  @override
  String get recorderOwnership006 => '我的录音卡';

  @override
  String get recorderOwnership007 => '转交录音卡';

  @override
  String get recorderOwnership008 => '解除录音卡归属';

  @override
  String get recorderOwnership009 => '卡内录音会保留，并可由下一位所有者接收。你的云端资料和本机副本仍归当前账号。';

  @override
  String get recorderOwnership010 => '账号密码';

  @override
  String get recorderOwnership011 => '我确认允许转交卡内已有录音。';

  @override
  String get recorderOwnership012 => '接收录音卡';

  @override
  String get recorderOwnership013 => '转交码';

  @override
  String get recorderOwnership014 => '我同意接收这张卡内已有的录音。';

  @override
  String get recorderOwnership015 => '接收录音卡';

  @override
  String get recorderOwnership016 => '一个账号可以绑定多张录音卡，每张卡同一时间只归属一个账号。';

  @override
  String get recorderOwnership017 => '登记、恢复或转交录音卡时，请在手机 App 中操作，并将录音卡放在附近。';

  @override
  String get recorderOwnership018 => '录音卡身份';

  @override
  String get recorderOwnership019 => '授权代次';

  @override
  String get recorderOwnership020 => '授权已加密备份至当前账号';

  @override
  String get recorderOwnership021 => '使用这张录音卡';

  @override
  String get recorderOwnership022 => '录音卡操作';

  @override
  String get recorderOwnership023 => '当前账号尚未登记录音卡。';

  @override
  String get recorderOwnership024 => '录音卡操作';

  @override
  String get recorderOwnership025 => '接收方';

  @override
  String get recorderOwnership026 =>
      'App 将确认设备身份、完整校验卡内文件、更换授权，并验证旧码失效。请保持录音卡在附近，期间不要开始录音。';

  @override
  String get recorderOwnership027 => '复制转交码';

  @override
  String get recorderOwnership028 => '接收方在“我的录音卡”中输入此码。此码不开放你的云端资料。';

  @override
  String get recorderOwnership029 => '更新时间';

  @override
  String get recorderOwnership030 => '请在手机 App 中继续此操作。';

  @override
  String get recorderOwnership031 => '继续设备验证';

  @override
  String get recorderOwnership032 => '验证设备并完成';

  @override
  String get recorderOwnership033 => '取消操作';

  @override
  String get recorderOwnership034 => '云端录音和笔记仍归原账号。';

  @override
  String get recorderOwnership035 => '登记这张录音卡';

  @override
  String get recorderOwnership036 => '这张录音卡将归属你的账号。卡内已有录音会按你的云处理设置同步。';

  @override
  String get recorderOwnership037 => '原设备码（需要时填写）';

  @override
  String get recorderOwnership038 => '新卡或本机已保存原设备码时可留空。';

  @override
  String get recorderOwnership039 => '登记录音卡';

  @override
  String get recorderOwnership040 => '查看录音卡操作';

  @override
  String get recorderOwnership041 => '无法核验录音卡身份。';

  @override
  String get recorderOwnership042 => '无法读取已保存的设备授权。';

  @override
  String get recorderOwnership043 => '无法保存录音卡身份。';

  @override
  String get recorderOwnership044 => '无法保存录音卡授权。';

  @override
  String get recorderOwnership045 => '正在核对录音卡归属';

  @override
  String get recorderOwnership046 => '请继续未完成的录音卡操作。';

  @override
  String get recorderOwnership047 => '请确认这张录音卡及卡内已有录音。';

  @override
  String get recorderOwnership048 => '请让原所有者转交这张录音卡。';

  @override
  String get recorderOwnership049 => '请联网后恢复录音卡授权。';

  @override
  String get recorderOwnership050 => '请联网后继续未完成的录音卡操作。';

  @override
  String get recorderOwnership051 => '请先确认当前连接的录音卡。';

  @override
  String get recorderOwnership052 => '请等待当前录音卡请求完成。';

  @override
  String get recorderOwnership053 => '正在验证录音卡授权';

  @override
  String get recorderOwnership054 => '旧授权仍可使用，转交尚未完成。';

  @override
  String get recorderOwnership055 => '录音卡已断开，请继续未完成的操作。';

  @override
  String get recorderOwnership056 => '卡内文件发生变化，完成转交期间请勿修改卡内内容。';

  @override
  String get recorderOwnership057 => '卡内文件校验未通过，转交尚未完成。';

  @override
  String get recorderOwnership058 => '请先完成录音和同步，再转交录音卡。';

  @override
  String get recorderOwnership059 => '请先完成录音和同步，再切换录音卡。';

  @override
  String get recorderOwnership061 => '正在更换录音卡授权';

  @override
  String get recorderOwnership062 => '正在读取录音卡身份';

  @override
  String get recorderOwnership063 => '正在重新连接以核验授权';

  @override
  String get recorderOwnership064 => '请先停止录音，再变更录音卡归属。';

  @override
  String get recorderOwnership065 => '正在校验卡内文件';

  @override
  String get recorderOwnership066 => '录音卡尚未确认授权变更，请继续未完成的操作。';

  @override
  String get recorderOwnership067 => '录音卡授权超时，请核对原设备码。';

  @override
  String get recorderOwnership068 => '设备授权恢复暂时不可用。';

  @override
  String get recorderOwnership069 => '无法恢复已保存的设备授权。';

  @override
  String get recorderOwnership070 => '这张录音卡不归属当前账号。';

  @override
  String get recorderOwnership071 => '请完成待处理的录音卡操作。';

  @override
  String get recorderOwnership072 => '此转交码不可用。';

  @override
  String get recorderOwnership073 => '此操作不可用。';

  @override
  String get recorderOwnership074 => '请刷新此转交操作。';

  @override
  String get recorderOwnership075 => '请先完成双方账号确认。';

  @override
  String get recorderOwnership076 => '请重新发起录音卡操作。';

  @override
  String get recorderOwnership077 => '请先继续完成设备验证。';

  @override
  String get recorderOwnership078 => '请刷新当前录音卡操作。';

  @override
  String get recorderOwnership079 => '请核验同一张录音卡及其新授权。';

  @override
  String get recorderOwnership080 => '请确认旧授权失效，且卡内文件保持完整。';

  @override
  String get recorderOwnership081 => '请先确认接收方。';

  @override
  String get recorderOwnership082 => '请检查账号密码。';

  @override
  String get recorderOwnership083 => '请稍后重试。';

  @override
  String get navigationRefresh => '刷新';

  @override
  String get navigationNext => '下一页';

  @override
  String get navigationPrevious => '上一页';

  @override
  String get deviceClaimRejectedOnly => '只有初次授权明确被拒绝后，才能重新登记。';

  @override
  String get deviceVerifySteps => '请按顺序完成设备验证。';

  @override
  String get deviceStartFirst => '请先开始设备验证。';

  @override
  String get deviceNewOperationsPaused => '暂时停止新的录音卡登记和转交。';

  @override
  String get label7ca4fbf49056 => '已删除的录音会保留在这里，直到你永久删除。';

  @override
  String get label7b8c3b6a1714 => '云端内容和手机上的本地副本将一并删除，以释放空间。';

  @override
  String get label7ac1710277d0 => '清空回收站';

  @override
  String get label029c636b9a50 => '清空回收站？';

  @override
  String get labelfa838c6a27e5 => '所有已删除内容及其本地副本都会被移除。';

  @override
  String get labela086066395cd => '已移入回收站';

  @override
  String get labela8283ade3185 => '撤销';

  @override
  String get labelc0e5d79302d0 => '已选择录音卡';

  @override
  String get labele57ae5d2c4a4 => '录音卡未确认操作';

  @override
  String get label1e577a37daf2 => '录音卡已连接';

  @override
  String get labeld01476dfee7e => '已加载';

  @override
  String get label4eb2e44d7305 => '正在解码音频';

  @override
  String get label3fa831e13e63 => '正在加载设备文件';

  @override
  String get label0e47c03bbd2d => '等待录音开始';

  @override
  String get labelb2a2568dd524 => '等待录音卡停止并保存';

  @override
  String get label6938ffbc5a52 => '等待录音卡暂停';

  @override
  String get label4deb2240394f => '等待录音卡继续';

  @override
  String get label4559b989b625 => '蓝牙扫描失败';

  @override
  String get label3ba7e7cb1f37 => '传输未及时开始，请重新连接后重试。';

  @override
  String get label080b96d349f1 => '正在加载设备状态和文件夹';

  @override
  String get label95fdb4800ee2 => '设备响应无效';

  @override
  String get label8094dcc1c6b3 => '录音卡无法读取此文件，请停止录音后重试。';

  @override
  String get label81ef2bfe3770 => '传输已中断，请重新连接后重试。';

  @override
  String get labelb989fad51804 => '传输过程中开始了录音，请先停止录音再传输文件。';

  @override
  String get labeld3a591b3fab2 => '请登录原账号以继续同步。';

  @override
  String get labelf772229f2308 => '正在检查待同步录音';

  @override
  String get label5339623da837 => '账号已切换，请重新连接后同步。';

  @override
  String get label47e47bca0d1e => '等待传输开始';

  @override
  String get labelee3d2f636647 => '文件传输超时或不完整，未生成可上传文件。';

  @override
  String get labela5c62f206197 => '音频同步未能完成';

  @override
  String get labelcfce761befa8 => '请求失败';

  @override
  String get label9a874de202cb => '请求未能完成';

  @override
  String get label49eb25f81970 => '请刷新设备状态或重新连接。';

  @override
  String get label0e8c13c841be => '正在上传团队音频';

  @override
  String get label5b6c9e3ac578 => '音频已上传，服务器处理中。';

  @override
  String get label6efc5d27f30b => '上传失败';

  @override
  String get label7497d27f9bf7 => '等待录音';

  @override
  String get label31ad2b835706 => '自动云处理已关闭';

  @override
  String get label47eaed3f03ed => '校验通过';

  @override
  String get label77ffbd2f2bc3 => '设备未提供校验值';

  @override
  String get label63b853306141 => '个文件夹';

  @override
  String get label3ebb153fb24e => '录音';

  @override
  String get labelacbb77435d3b => '录音';

  @override
  String get labelc36d819e7bc6 => '使用';

  @override
  String get label8a122ea399dd => '来源转写';

  @override
  String get labelf4e871ec79db => '录音无法开始。';

  @override
  String get labelffb4b44abb4f => '全部模板';

  @override
  String get label830ec7f812f9 => '上次使用';

  @override
  String get recorderNearbyPermission => '请在 Android 设置中允许 Teno 访问附近设备。';

  @override
  String get recorderLocationPermission =>
      '请在 Android 设置中授予 Teno 位置权限，以扫描附近设备。';

  @override
  String get recorderLocationOff => '请在 Android 设置中打开系统定位，以扫描附近设备。';

  @override
  String get recorderNearbyFound => '已发现附近设备，可点选录音卡检查服务。';

  @override
  String get recorderServiceReadFailed => '未能读取录音卡服务，请重试。';

  @override
  String get label58ea5a145c6a => '个人空间';

  @override
  String get labelec70b4a614bf => '切换工作空间';

  @override
  String get labeldf0caf1b27bd => '新建工作空间';

  @override
  String get labele29c9398edb6 => '最近文件';

  @override
  String get label455e7ef23538 => '这个工作空间还没有文件';

  @override
  String get labela0859ef85c0a => '应用模板';

  @override
  String get labeldb07192b3f0d => '添加地点';

  @override
  String get labelc243c93b3462 => '会议地点';

  @override
  String get label39914936b18f => '录音时间';

  @override
  String get labelbf2d27f6f568 => '上传时间';

  @override
  String get labelf55902b27a26 => '对此笔记提问';

  @override
  String get addRecorder => '添加录音卡';

  @override
  String get recorderWake => '唤醒录音卡';

  @override
  String get recorderPairingHint => '打开 JWD 录音卡，并将它靠近手机。';

  @override
  String get recorderSerialNumber => '序列号';

  @override
  String get recorderFirmwareUpdate => '固件更新';

  @override
  String get recorderFirmwareCurrent => '当前固件版本';

  @override
  String get recorderFirmwareUnavailable => 'TENO 暂无可用的固件更新包。';

  @override
  String get recorderFirmwareRead => '读取固件版本';

  @override
  String get recorderUnpair => '解绑设备';

  @override
  String get recorderUnpairQuestion => '解绑这张录音卡？';

  @override
  String get recorderUnpairHint => '将从本机移除此录音卡，卡内和 TENO 中的录音会保留。';

  @override
  String get recorderRemoved => '已从本机移除录音卡';

  @override
  String get recorderVerifying => '正在校验完整录音';

  @override
  String get recorderTransferInterrupted => '录音卡同步中断';

  @override
  String get recorderCleanup => '正在清理卡内已保存的录音';

  @override
  String get recorderCleanupFailed => '部分录音未能从录音卡删除';

  @override
  String get recorderRemoveBusy => '请先完成录音和同步，再解绑设备。';

  @override
  String get recorderRemoveError => '无法解绑录音卡，请重试。';

  @override
  String get recorderWebConnect => '请在 Teno 手机 App 中连接并同步录音器。';

  @override
  String get recorderUnreportedSerial => '暂未获取';

  @override
  String get recorderLocalVerifyFailed => '录音文件校验失败。';

  @override
  String haloSyncedCount(int count) {
    return '已同步 $count 条录音';
  }

  @override
  String haloSavedCount(int done, int total) {
    return '本批已保存 $done / $total 条';
  }

  @override
  String haloFilePercent(int percent) {
    return '当前文件 $percent%';
  }

  @override
  String get haloWaitData => '等待录音卡响应';

  @override
  String get haloWaitDevice => '等待录音卡连接';

  @override
  String get haloWaitEnd => '等待录音卡确认';

  @override
  String get haloResuming => '正在恢复同步';

  @override
  String get haloRetryNow => '立即重试';

  @override
  String get haloQueued => '等待传输';

  @override
  String get haloDeviceDetails => '设备信息';

  @override
  String get haloWakeTitle => '唤醒 Halo';

  @override
  String get haloWakeHelp => '长按中央圆形录音键 2–3 秒。绿灯常亮后，把 Halo 放在手机旁。';

  @override
  String get haloChargeTitle => '给 Halo 充电';

  @override
  String get haloChargeHelp => '从 Halo 底部接入充电线。充电时绿灯闪烁，拔线后再试。';

  @override
  String get haloShowButton => '查看录音键位置';

  @override
  String get haloNoResponse => '按键没反应？查看充电方法';

  @override
  String get haloConnectHelp => '连接帮助';

  @override
  String get haloConnectLater => '稍后连接';

  @override
  String get haloBound => 'Halo 已绑定其他账号';

  @override
  String get haloBoundHelp => '请先在原账号中解除绑定，再重新连接。';

  @override
  String get haloNotFound => '未找到 Halo';

  @override
  String get haloPreviewHelp => '仅供预览。此标签页使用模拟设备和录音。';

  @override
  String get haloOtherAccount => '模拟已绑定其他账号';

  @override
  String get haloDemoBattery => '模拟电量';

  @override
  String get haloDemoReconnect => '模拟重连 Halo';

  @override
  String get noteOverviewTab => '总结';

  @override
  String get noteTodoTab => '待办事项';

  @override
  String get noteAttachmentsTab => '附件';

  @override
  String get noteMoveTo => '移动到';

  @override
  String get noteStyle => '风格';

  @override
  String get noteTags => '标签';

  @override
  String get noteAddTag => '添加标签';

  @override
  String get noteCurrentFolder => '当前文件夹';

  @override
  String get noteNoTodos => '这篇笔记暂无待办事项。';

  @override
  String get noteNoAttachments => '暂无附件。';

  @override
  String get noteAddAttachment => '添加附件';

  @override
  String get noteLinkedEvent => '关联会议';

  @override
  String get noteChooseAttachment => '请选择文档或图片。';

  @override
  String get noteLocalChecklist => '勾选状态保存在本机。';

  @override
  String get noteAllSpeakers => '全部说话人';

  @override
  String get noteSearchOriginal => '搜索当前原稿';

  @override
  String get noteSearchCleaned => '搜索当前整理稿';

  @override
  String get noteSearchEdited => '搜索编辑稿';

  @override
  String get noteNoMatches => '没有匹配的转写内容';

  @override
  String get noteAllSegments => '这位说话人没有匹配的片段。';

  @override
  String get noteRawHint => '保留口语与重复';

  @override
  String get noteCleanHint => '精简口语、补标点与分段';

  @override
  String get noteEditedHint => '包含手动修改的内容';

  @override
  String get noteNoTags => '暂无标签。';

  @override
  String get noteSeek => '定位播放进度';

  @override
  String get noteChooseSpeaker => '筛选说话人';

  @override
  String get noteRewrite => '改写摘要';

  @override
  String noteMatchCount(int count) {
    return '找到 $count 个匹配片段';
  }

  @override
  String noteTodoCount(int done, int total) {
    return '已完成 $done / $total 项';
  }

  @override
  String get noteRewritePrompt => '请在保留原文事实的前提下，将这份摘要改写得更简洁。';

  @override
  String get noteShareTranscript => '分享当前稿件文字';

  @override
  String get noteShareVariantHint => '可在分享菜单中直接分享当前稿件文字。';

  @override
  String get noteLinkMeeting => '关联会议';

  @override
  String get noteNoMeetings => '暂无已保存的会议。';

  @override
  String get noteUnlinkMeeting => '取消关联会议';

  @override
  String get noteMoreOptions => '更多选项';

  @override
  String get noteUnavailable => '这条笔记已不可用。';

  @override
  String get selectHaloDevice => '选择设备';

  @override
  String get haloChooseTitle => '连接你的设备';

  @override
  String get haloChooseSubtitle => '选择设备，开始连接';

  @override
  String get haloPairedTitle => '连接成功';

  @override
  String get haloPairedText => '你的 Teno Halo 已连接。';

  @override
  String get haloPairingBegin => '开始体验';

  @override
  String get haloPairConnect => '连接 Teno Halo';

  @override
  String get haloConnectAction => '连接';

  @override
  String get haloEstimate => '当前电量预计可录音';

  @override
  String get haloEstimateDemo => '演示估算';

  @override
  String get haloDeviceName => '设备名称';

  @override
  String get haloMode => '录音模式';

  @override
  String get haloGeneralMode => '一般模式';

  @override
  String get haloFind => '查找设备';

  @override
  String get haloFindHelp => '请核对 Halo 上的设备名称和序列号。';

  @override
  String get haloSimHomeTitle => '个人录音';

  @override
  String get haloSimHomeLabel => '录音卡预览 · 演示数据';

  @override
  String get haloSimHomeAction => '连接 Halo';

  @override
  String get haloSimEntry => 'JWD 连接模拟器';

  @override
  String get haloLock => '锁屏预览';

  @override
  String get haloIsland => '灵动岛预览';

  @override
  String get haloSystemPreview => 'iOS 系统外观演示';

  @override
  String get haloShowProgress => '查看同步状态';

  @override
  String get haloNoActiveTransfer => '当前没有传输任务';

  @override
  String get personalAllFolders => '全部文件夹';

  @override
  String get sourceFollowingAudio => '跟随';

  @override
  String get haloPreviewBound => '设备已绑定其他账号';

  @override
  String get noteStyleSheetTitle => '选择摘要风格';

  @override
  String get haloScanningNow => '正在搜索附近的录音卡';

  @override
  String get haloMissingNow => '未找到录音卡';

  @override
  String get haloConnectingNow => '正在连接录音卡';

  @override
  String get haloTransferGroup => '传输';

  @override
  String get noteUnavailableHere => '笔记暂不可用';

  @override
  String get noteNewTagInput => '新增标签';

  @override
  String get noteAddTagAction => '添加';

  @override
  String haloSyncCurrent(int index, int total) {
    return '正在从 Halo 同步录音 · 第 $index / $total 条';
  }

  @override
  String haloSyncTally(int done, int total) {
    return '已完成 $done / $total 条';
  }

  @override
  String haloSyncQueueCount(int count) {
    return '本次同步的 $count 条录音';
  }

  @override
  String get haloSyncDropped => '连接已断开 · 重连后自动继续';

  @override
  String get haloSyncAwaitConnection => '等待重新连接';

  @override
  String get haloSyncWaitingRow => '等待重连';

  @override
  String get haloSyncChecking => '正在检查…';

  @override
  String haloSyncPercent(int percent) {
    return '传输中 $percent%';
  }

  @override
  String get haloSyncDone => '已同步';

  @override
  String get haloSkippedReadError => '已跳过 · 重试两次后录音卡仍报告读取错误';

  @override
  String get haloSkippedStopped => '已跳过 · 重试两次后录音卡仍停止传输';

  @override
  String haloSyncWithSkips(int saved, int skipped) {
    return '已保存 $saved 条，已跳过 $skipped 条';
  }

  @override
  String get haloSyncSequential => '逐条传输，本机校验并保存后清理原件。';

  @override
  String haloSyncPreviewSpeed(String rate) {
    return '$rate KB/s（演示）';
  }

  @override
  String haloDurationMinutes(int minutes, String seconds) {
    return '$minutes分$seconds秒';
  }

  @override
  String haloDurationHours(int hours, String minutes, String seconds) {
    return '$hours小时$minutes分$seconds秒';
  }

  @override
  String get haloSystemComplete => '传输完成';

  @override
  String get haloSystemTransferring => '传输中…';

  @override
  String haloSystemFileCount(int total, int done) {
    return '来自 Halo 的 $total 个文件 · 已完成 $done/$total';
  }

  @override
  String get haloSystemDesktop => '手机桌面示意';

  @override
  String get haloSystemLockReturn => '点击传输卡片，模拟解锁后返回 App';

  @override
  String get haloSystemIslandReturn => '点击灵动岛，返回 App 查看同步明细';

  @override
  String get haloAddDevice => '添加设备';

  @override
  String get haloSimulatorOutcome => '连接结果';

  @override
  String get haloSimulatorFound => '发现设备';

  @override
  String get haloSimulatorMissing => '未找到设备';

  @override
  String get haloSimulatorBound => '已绑定其他账号';

  @override
  String get haloSimulatorNormalPower => '正常电量';

  @override
  String get haloSimulatorLowPower => '低电量';

  @override
  String get haloSimulatorCharging => '充电中';

  @override
  String get haloSimulatorUnknownPower => '无法估算';

  @override
  String get haloSimulatorOffline => '已断开';

  @override
  String get homeSearchRecordings => '搜索录音';

  @override
  String get homeNoMatches => '没有匹配的录音';

  @override
  String get homeFolderCollapse => '收起';

  @override
  String get homeFoldersEmpty => '暂无文件夹';

  @override
  String get homeSearchAll => '搜索全部资料';

  @override
  String get homeViewTags => '查看标签';

  @override
  String get homeOpenTrash => '移入后，可在回收站中永久删除这个文件。';

  @override
  String get homeNoTags => '暂无标签';

  @override
  String get haloPreviewSurface => '体验位置';

  @override
  String get haloPreviewInApp => 'App 内';

  @override
  String get haloPreviewLock => 'iOS 锁屏';

  @override
  String get haloPreviewIsland => 'iOS 灵动岛';

  @override
  String get haloSimDisconnect => '模拟断开';

  @override
  String get haloSimReconnect => '模拟重连';

  @override
  String get haloSimRestart => '重新演示';

  @override
  String get haloSyncPreviewInfo => '本地演示数据与 iOS 外观示意。重连后核对已接收的数据并继续传输。';

  @override
  String get haloIdleCaption => '关机时，长按中央录音键 2–3 秒';

  @override
  String get haloIdleNote => '按住中央圆形按键';

  @override
  String get haloPressCaption => '保持长按，等待设备响应';

  @override
  String get haloPressNote => '保持按住约 2–3 秒';

  @override
  String get haloReadyCaption => '绿灯常亮，表示设备已进入待机';

  @override
  String get haloReadyNote => '已经亮绿灯时，无需再次长按';

  @override
  String get haloPrepareCaption => '若长按后仍无反应，请先充电';

  @override
  String get haloPrepareNote => '从 Teno 标志正下方接入充电线';

  @override
  String get haloInsertCaption => '将充电线插入底部接口';

  @override
  String get haloInsertNote => '连接合规的 5V 充电器';

  @override
  String get haloChargeCaption => '绿灯闪烁，表示正在充电';

  @override
  String get haloChargeNote => '请勿边充电边使用';

  @override
  String get haloUnplugCaption => '充电后，拔下充电线再试';

  @override
  String get haloUnplugNote => '此处仅演示拔线动作，不代表已经充满';

  @override
  String get haloResetCaption => '拔线后，再尝试开机连接';

  @override
  String get haloResetNote => '长按中央录音键 2–3 秒';

  @override
  String get haloSearchPaused => '已暂停连接';

  @override
  String get haloSearchFound => '已发现 Teno Halo';

  @override
  String get haloSearchActive => '正在搜索附近设备…';

  @override
  String get haloSearchRestart => '重新开始连接';

  @override
  String get haloSearchReopenFound => '查看已发现设备';

  @override
  String get haloSearchHelp => '找不到设备？';

  @override
  String get haloPlayGuide => '播放动画';

  @override
  String get haloPauseGuide => '暂停动画';

  @override
  String get haloReplayGuide => '重播动画';

  @override
  String get haloPairingProgress => '正在连接…';

  @override
  String get haloMissingStandby => '请确认设备处于绿灯常亮的待机状态，并将它靠近手机。';

  @override
  String get haloMissingCharge => '若无法开机，请先充电。请勿边充电边使用。';

  @override
  String get haloTryAgain => '再试一次';

  @override
  String get haloConnectedGeneral => '设备已连接 · 一般模式';

  @override
  String get haloAccountBinding => '账号绑定';

  @override
  String get haloBoundExplain => '暂时无法连接到当前账号。请先使用原账号解除绑定，再回来连接。';

  @override
  String get haloUnbindQuestion => '如何解绑设备？';

  @override
  String get haloUnbindExplain => '使用绑定此设备的原账号登录，解除设备绑定后，再切换回当前账号连接。';

  @override
  String get haloUnbindPending => '具体操作入口待核对，当前演示不执行解绑。';

  @override
  String get haloAcknowledged => '知道了';

  @override
  String get haloWelcomeReady => '现在可以开始使用。';

  @override
  String get haloDevicePersonal => '个人';

  @override
  String get haloBatteryLevel => '电池电量';

  @override
  String get haloDisconnectOrUnlink => '断开连接或解绑设备';

  @override
  String get haloRuntimeOffline => '当前电量预计可录音：连接后查看';

  @override
  String get haloRuntimeNormal => '当前电量预计可录音：约 6 小时';

  @override
  String get haloRuntimeLow => '当前电量预计可录音：约 30 分钟';

  @override
  String get haloRuntimeCharging => '当前电量预计可录音：正在充电';

  @override
  String get haloRuntimeUnknown => '当前电量预计可录音：暂无法估算';

  @override
  String get haloBatteryOfflineHint => '设备已断开，不显示过期电量或续航时间。';

  @override
  String get haloBatteryNormalHint => '基于一般模式估算，实际时长会随使用情况变化。';

  @override
  String get haloBatteryLowHint => '电量较低，长时间录音前建议先充电。';

  @override
  String get haloBatteryChargingHint => '请勿边充电边使用。拔线后更新录音时长估算。';

  @override
  String get haloBatteryUnknownHint => '暂未取得可靠续航估算，仍可查看当前电量。';

  @override
  String get haloRuntimeDemo => '续航数值仅为交互演示，非 Halo 实测';

  @override
  String get haloTransferHeading => '传输到 Teno';

  @override
  String get haloPrivacyAndSecurity => '隐私与安全';

  @override
  String get haloDeviceDemoData => '电量、序列号及版本为演示值。设置入口可进入查看核对边界；未展示的子流程不执行。';

  @override
  String get haloBatteryMode => '估算模式';

  @override
  String get haloBatteryCalibration =>
      '本页为拟定交互。百分比及录音时长均为演示值，正式估算需 CTO 与供应商按 Halo 实测校准；不是录音时长保证。';

  @override
  String get haloVersionNow => '当前版本';

  @override
  String get haloVersionDemo => '（演示）';

  @override
  String get haloFirmwarePending => '更新子流程待核对';

  @override
  String get haloFirmwareProcess => '已保留更新入口。新版本检查、升级条件及失败恢复需核对供应商流程后补齐。';

  @override
  String get haloFirmwareLocal => '本地不检查、不下载、不升级，也不将未检查显示为“已是最新版本”。';

  @override
  String get haloSettingVerified => '入口已核对 · 子流程待核对';

  @override
  String get haloFindEvidence => '视频已展示“隐私与安全”中的“查找”入口，未展开。';

  @override
  String get haloDisconnectEvidence => '视频底部为一个合并入口，未展开后续选项。';

  @override
  String get haloFindBoundary => 'Halo 支持的查找方式及触发条件待核对，不预设响铃、振动、定位或系统查找网络能力。';

  @override
  String get haloDisconnectBoundary =>
      '暂时断开连接与解除账号绑定是不同操作。选项、确认文案和对未同步录音的影响，需核对后再设计。';

  @override
  String get haloFindLocal => '当前不触发设备、不读取位置，也不模拟查找成功。';

  @override
  String get haloDisconnectLocal => '当前不执行断开或解绑，不删除任何录音，不模拟操作完成。';

  @override
  String get haloBackToDetails => '返回设备详情';

  @override
  String get notebook95e9428650b4 => '添加文件或图片';

  @override
  String get notebookf4463a178555 => '选择本地文件或图片';

  @override
  String get notebookeb7eb7a8196c => '选择文件';

  @override
  String get notebook7c350a73a14c => '选择这条笔记所属的会议';

  @override
  String get notebook4e618f42ac1e => '收起回答';

  @override
  String get notebook582da7eca10d => '简洁要点';

  @override
  String get notebookd435d442a967 => '复制笔记摘要';

  @override
  String get notebook7eee33430243 => '复制摘要';

  @override
  String get notebooke8e908b8b9c0 => '标签保存失败';

  @override
  String get notebookde039b9a9453 => '自定义模板';

  @override
  String get notebookc7874aaa0fab => '显示名称';

  @override
  String get notebook9ce00474bace => '输入标签名称';

  @override
  String get notebook33504effc8b8 => '导出笔记 · TXT';

  @override
  String get notebookb701819a21b2 => '选择后仅显示对应说话人的片段。';

  @override
  String get notebook3988447fd30c => '给我重点整理…';

  @override
  String get notebookcf1e2608ed6f => '会议来源';

  @override
  String get notebook9fb4b09842fa => '不关联会议';

  @override
  String get notebook6aa90334dab6 => '笔记正文';

  @override
  String get notebook569ac075dcd4 => '录音操作';

  @override
  String get notebooka4be29f8457d => '重新生成摘要';

  @override
  String get notebook9926c61c8ae4 => '搜索风格';

  @override
  String get notebook034e1e68c0e8 => '选择会议来源';

  @override
  String get notebookc2dedfe4d5ad => '已改写摘要';

  @override
  String get notebook969021dcd308 => '点击时间可定位录音片段';

  @override
  String get notebook73f146836d06 => '仅修改这台设备上的显示名称。';

  @override
  String get notebook0ba83cb8e8ae => '你的问题';

  @override
  String get notebooka16a4eda7cb2 => '回答';

  @override
  String get notebook0fcc6594fca6 => '移除附件';

  @override
  String get notebook3d08ced31bd8 => '将这份附件移入回收站？';

  @override
  String get notebooke172754c14c8 => '从这条录音移除此附件？';

  @override
  String get recordingRowMore => '更多';

  @override
  String get notebookSend => '发送';

  @override
  String get homeRowOpen => '打开';

  @override
  String get notebookc614ba7c453c => '自动';

  @override
  String get notebooke296ede24dcd => '摘要改写';

  @override
  String get notebookc98fccc5243a => '录音播放';

  @override
  String get notebook298c39056151 => '正在播放';

  @override
  String get sourceNameSpeakerAction => '命名';

  @override
  String get notebook07cfdc2d32a8 => '选择这篇摘要的整理方式。';

  @override
  String get notebook41fb96cc1e79 => '重新生成后，可在版本历史中查看上一稿。';

  @override
  String get notebookc4660ba5a177 => '例如：会议复盘';

  @override
  String get notebook54af414a0eba => '输入你希望如何整理…';

  @override
  String get notebook3ea4aa42b599 => '保存后，可在其他录音中选用这个模板。';

  @override
  String get notebookf73892470aee => '这些标签用于这条录音及其笔记。';

  @override
  String get notebookf50992971748 => '选中的文件会显示在这条录音的「附件」中。';

  @override
  String get notebooke61880f0a903 => '移动到文件夹';

  @override
  String get copySummaryField => '待复制摘要';

  @override
  String get copyTranscriptField => '待复制原稿';

  @override
  String get copyPermissionHint => '若浏览器不允许访问剪贴板，可在上方选中文字复制。';

  @override
  String get notebook26bfbd5c83f9 => '未选择任何文件';

  @override
  String get notebook748f8e98c1c8 => '保留口语、重复及原有表达';

  @override
  String get notebook36ee6ea4d531 => '精简口语、补标点与分段，时间点保持对应';
}
