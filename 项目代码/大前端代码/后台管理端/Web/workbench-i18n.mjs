// Created by Jobs. 本页专用词条沿用共享选择器的语言，不改动其它客户端的语言资源。
const locales = ['zh-TW','en','ja','fr','es','de','ru','ko','bo'];
const labels = {
  "收起菜单": ["收起選單","Collapse menu","メニューを閉じる","Réduire le menu","Contraer menú","Menü einklappen","Свернуть меню","메뉴 접기","དཀར་ཆག་བསྡུ།"],
  "展开菜单": ["展開選單","Expand menu","メニューを開く","Ouvrir le menu","Expandir menú","Menü öffnen","Открыть меню","메뉴 펼치기","དཀར་ཆག་འགྲེམ།"],
  "快捷入口": ["快捷入口","Shortcuts","ショートカット","Raccourcis","Accesos rápidos","Direktzugriff","Быстрый доступ","바로가기","མྱུར་འཇུག"],
  "业务概况": ["業務概況","Overview","業務概要","Aperçu","Resumen","Überblick","Обзор","업무 개요","ལས་དོན་སྤྱི་བཤད།"],
  "工单分布": ["工單分布","Order breakdown","作業状況","Répartition des ordres","Estados de órdenes","Auftragsübersicht","Статусы заявок","작업 현황","ལས་ཐོའི་ཁྱབ་ཚུལ།"],
  "1年": ["1年","1 yr","1年","1 an","1 año","1 Jahr","Год","1년","ལོ་1"],
  "半年": ["半年","6 mo","半年","6 mois","6 meses","6 Mon.","6 мес.","6개월","ཟླ་6"],
  "一个季度": ["一季","3 mo","3か月","3 mois","3 meses","3 Mon.","3 мес.","3개월","ཟླ་3"],
  "一个月": ["一個月","1 mo","1か月","1 mois","1 mes","1 Mon.","1 мес.","1개월","ཟླ་1"],
  "半个月": ["半個月","15 days","15日","15 j","15 días","15 T.","15 дн.","15일","ཉིན་15"],
  "一周": ["一週","1 wk","1週間","1 sem.","1 sem.","1 Wo.","Неделя","1주","བདུན་ཕྲག་1"],
  "待处理": ["待處理","Pending","未対応","En attente","Pendiente","Offen","В ожидании","처리 대기","སྒྲུབ་རྒྱུ།"],
  "工单总数": ["工單總數","All orders","全件数","Total","Total","Gesamt","Всего","전체 작업","ལས་ཐོ་སྤྱི་གྲངས།"],
  "按创建日期统计当前状态": ["按建立日期統計目前狀態","Current status by creation date","作成日ごとの現在の状態","État actuel par date de création","Estado actual por fecha de creación","Aktueller Stand nach Erstellungsdatum","Текущий статус по дате создания","생성일 기준 현재 상태","གསར་བཟོའི་ཚེས་གྲངས་ལྟར་གྱི་ད་ལྟའི་གནས་སྟངས།"],
  "项目列表": ["專案清單","Projects","プロジェクト一覧","Projets","Proyectos","Projekte","Проекты","프로젝트 목록","རྣམ་གྲངས་ཐོ་གཞུང་།"],
  "项目编号": ["專案編號","Project ID","案件番号","Nº de projet","N.º de proyecto","Projektnr.","Номер проекта","프로젝트 번호","རྣམ་གྲངས་ཨང་།"],
  "状态": ["狀態","Status","状態","État","Estado","Status","Статус","상태","གནས་སྟངས།"],
  "阶段进度": ["階段進度","Stage","進捗","Étape","Fase","Phase","Этап","진행 단계","རིམ་པ།"],
  "计划完成日期": ["計畫完成日期","Planned finish","完了予定日","Fin prévue","Fin prevista","Geplantes Ende","Плановая дата","완료 예정일","འཆར་གཞིའི་མཇུག་སྒྲིལ་ཚེས་གྲངས།"],
  "清空日期": ["清除日期","Clear date","日付を消去","Effacer la date","Borrar fecha","Datum löschen","Очистить дату","날짜 지우기","ཚེས་གྲངས་བསུབ།"],
  "未设置": ["未設定","Not set","未設定","Non définie","Sin definir","Nicht gesetzt","Не задано","미설정","བཀོད་མེད།"],
  "未指派": ["未指派","Unassigned","未割当","Non attribué","Sin asignar","Nicht zugewiesen","Не назначен","미배정","བགོས་མེད།"],
  "已逾期": ["已逾期","Overdue","期限超過","En retard","Vencido","Überfällig","Просрочено","기한 초과","དུས་ལས་ཡོལ།"],
  "今日到期": ["今日到期","Due today","本日期限","Aujourd’hui","Vence hoy","Heute fällig","Сегодня","오늘 마감","དེ་རིང་དུས་རྫོགས།"],
  "明日到期": ["明日到期","Due tomorrow","明日期限","Demain","Vence mañana","Morgen fällig","Завтра","내일 마감","སང་ཉིན་དུས་རྫོགས།"],
  "离线演示": ["離線示範","Offline demo","オフラインデモ","Démo hors ligne","Demo sin conexión","Offline-Demo","Демо офлайн","오프라인 데모","དྲ་མེད་དཔེ་སྟོན།"],
  "监控不可用": ["監控無法使用","Monitoring unavailable","監視不可","Surveillance indisponible","Monitorización no disponible","Überwachung nicht verfügbar","Мониторинг недоступен","모니터링 불가","ལྟ་ཞིབ་བྱ་མི་ཐུབ།"],
  "网关": ["閘道","Gateway","ゲートウェイ","Passerelle","Pasarela","Gateway","Шлюз","게이트웨이","དྲ་སྒོ།"],
  "身份认证": ["身分驗證","Identity","認証","Authentification","Identidad","Identität","Вход","인증","ཐོབ་ཐང་ར་སྤྲོད།"],
  "通讯录": ["通訊錄","Contacts","連絡先","Contacts","Contactos","Kontakte","Контакты","연락처","འབྲེལ་ཐོ།"],
  "会话": ["交談","Conversations","会話","Discussions","Conversaciones","Gespräche","Беседы","대화","གླེང་མོལ།"],
  "消息": ["訊息","Messages","メッセージ","Messages","Mensajes","Nachrichten","Сообщения","메시지","འཕྲིན་ཐུང་།"],
  "媒体": ["媒體","Media","メディア","Médias","Multimedia","Medien","Медиа","미디어","སྨྱན་སྦྱོར།"],
  "配置管理": ["設定管理","Configuration","構成管理","Configuration","Configuración","Konfiguration","Настройки","설정","སྒྲིག་བཀོད།"],
  "恢复日志": ["復原日誌","Recovery log","復旧ログ","Journal de reprise","Registro de recuperación","Wiederherstellungsprotokoll","Журнал восстановления","복구 로그","སླར་གསོའི་ཟིན་ཐོ།"],
  "治理": ["治理","Governance","ガバナンス","Gouvernance","Gobernanza","Verwaltung","Управление","관리","དོ་དམ།"],
  "设备同步": ["裝置同步","Device sync","端末同期","Synchro appareils","Sincronización","Gerätesync","Синхронизация","기기 동기화","སྒྲིག་ཆས་མཉམ་འགྲོས།"],
  "正常": ["正常","Healthy","正常","Normal","Normal","Normal","В норме","정상","རྒྱུན་ལྡན།"],
  "超载": ["過載","Overloaded","過負荷","Surcharge","Sobrecarga","Überlastet","Перегрузка","과부하","ཐེག་ཚད་ལས་བརྒལ།"],
  "故障": ["故障","Failed","障害","Panne","Fallo","Störung","Сбой","장애","སྐྱོན།"],
  "数据库": ["資料庫","Database","データベース","Base de données","Base de datos","Datenbank","База данных","데이터베이스","གཞི་གྲངས་མཛོད།"],
  "超时": ["逾時","Timeout","タイムアウト","Délai dépassé","Tiempo agotado","Zeitlimit","Тайм-аут","시간 초과","དུས་ཡོལ།"],
  "连接池": ["連線池","Connection pool","接続プール","Pool de connexions","Conexiones","Verbindungspool","Пул соединений","연결 풀","འབྲེལ་མཐུད་ཚོགས།"],
  "延迟": ["延遲","Latency","遅延","Latence","Latencia","Latenz","Задержка","지연","འགྱངས་ཚད།"],
  "服务监控": ["服務監控","Service health","サービス監視","État des services","Estado de servicios","Dienststatus","Мониторинг служб","서비스 모니터링","ཞབས་ཞུའི་ལྟ་ཞིབ།"],
  "未配置监控": ["尚未設定監控","Not configured","未設定","Non configuré","Sin configurar","Nicht eingerichtet","Не настроено","미설정","སྒྲིག་བཀོད་བྱས་མེད།"],
  "监控配置异常": ["監控設定錯誤","Invalid configuration","設定エラー","Configuration invalide","Configuración errónea","Konfigurationsfehler","Ошибка настройки","설정 오류","སྒྲིག་བཀོད་ནོར་བ།"],
  "监控授权失败": ["監控授權失敗","Access denied","認証失敗","Accès refusé","Acceso denegado","Zugriff verweigert","Нет доступа","권한 없음","དབང་ཆ་མེད།"],
  "监测已过期": ["監測已過期","Stale reading","監視期限切れ","Mesure périmée","Datos caducados","Veraltet","Данные устарели","오래된 데이터","དུས་ལས་ཡོལ།"],
  "正在检测": ["正在檢測","Checking","確認中","Vérification","Comprobando","Prüfung","Проверка","확인 중","ཞིབ་བཤེར།"],
  "项目数据未加载": ["專案資料未載入","Project data unavailable","案件データ未取得","Projets indisponibles","Proyectos no disponibles","Projekte nicht verfügbar","Проекты недоступны","프로젝트 로드 실패","རྣམ་གྲངས་མ་བླངས།"],
  "阶段按受理、报价、执行、交付、结算、完结展示。点击计划日期可调整或清空。": ["顯示受理、報價、執行、交付、結算、完結六階段。點選計畫日期可調整或清除。","Stages cover intake, quote, execution, delivery, settlement and closure. Select a date to change or clear it.","受付、見積、実施、納品、精算、完了の6段階。日付を選んで変更・クリア。","Réception, devis, exécution, livraison, règlement et clôture. Sélectionnez la date pour la modifier ou l’effacer.","Recepción, oferta, ejecución, entrega, liquidación y cierre. Seleccione la fecha para cambiarla o borrarla.","Annahme, Angebot, Ausführung, Lieferung, Abrechnung und Abschluss. Datum zum Ändern oder Löschen wählen.","Приём, смета, работа, доставка, расчёт и закрытие. Нажмите дату для изменения или очистки.","접수, 견적, 실행, 납품, 정산 및 종료 단계입니다. 날짜를 선택해 변경하거나 지우세요.","ངོས་ལེན། རིན་གོང་། ལག་བསྟར། རྩིས་སྤྲོད། རྩིས་གཙང་། མཇུག་སྒྲིལ། ཚེས་གྲངས་བསྒྱུར་བའམ་བསུབ་ཐུབ།"],
  "全部项目": ["全部專案","All projects","すべての案件","Tous les projets","Todos los proyectos","Alle Projekte","Все проекты","전체 프로젝트","རྣམ་གྲངས་ཚང་མ།"]
};
const sources = new WeakMap();

export function localizeWorkbench(root) {
  const index = locales.indexOf(document.documentElement.lang);
  const walker = document.createTreeWalker(root,NodeFilter.SHOW_TEXT);
  for(let node=walker.nextNode();node;node=walker.nextNode()) {
    if (node.parentElement.closest('[data-no-translate],pre,textarea,script,style')) continue;
    const source = sources.get(node) || node.nodeValue.trim();
    if (!Object.hasOwn(labels,source)) continue;
    sources.set(node,source);
    const text = labels[source][index] || source;
    if(node.nodeValue.trim()!==text) node.nodeValue=node.nodeValue.replace(node.nodeValue.trim(),text);
  }
  for(const element of root.querySelectorAll('[data-plan],#menu-toggle')) {
    const key = element.hasAttribute('data-plan') ? '计划完成日期' : element.getAttribute('aria-expanded')==='false'?'展开菜单':'收起菜单';
    element.title = labels[key][index] || key;
    if(element.id==='menu-toggle') element.setAttribute('aria-label',element.title);
  }
}
