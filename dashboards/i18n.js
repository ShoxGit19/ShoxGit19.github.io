// Dashboard matnlarini ?lang=en|uz|ru bo'yicha tarjima qiladi.
(() => {
  const lang = new URLSearchParams(location.search).get("lang") || "en";
  document.documentElement.lang = lang;

  // sahifadagi matn: [o'zbekcha, ruscha]
  const WORDS = {
    // Health
    "Patients Demographics": ["Bemorlar demografiyasi", "Демография пациентов"],
    "Key Trends": ["Asosiy tendensiyalar", "Основные тренды"],
    "Treatment & Cost": ["Davolaş va xarajat", "Лечение и расходы"],
    "NATIONAL HEALTH": ["MILLIY SALOMATLIK", "ЗДОРОВЬЕ НАЦИИ"],
    "Month": ["Oy", "Месяц"], "Year": ["Yil", "Год"], "All": ["Hammasi", "Все"],
    "Medical Condition": ["Kasallik", "Заболевание"], "Hospital": ["Şifoxona", "Больница"],
    "Admitted Patients": ["Bemorlar soni", "Пациенты"],
    "Rooms/Bedspace": ["Xonalar", "Палаты"],
    "Avg Billing Amount": ["Örtaça hisob", "Средний счёт"],
    "Doctors": ["Şifokorlar", "Врачи"],
    "Avg LOS (Days)": ["Yotiş (kun)", "Срок (дни)"],
    "Avg age": ["Örtaça yoş", "Средний возраст"],
    "Normal Results": ["Meʼyorda", "Норма"],
    "Inconclusive Results": ["Noaniq", "Неясно"],
    "Abnormal Results": ["Oğiş bor", "Отклонения"],
    "Select a medical condition (or click a picture) to see its description.": ["Tavsifini köriş uçun kasallikni tanlang yoki rasmni bosing.", "Выберите заболевание или нажмите на картинку, чтобы увидеть описание."],
    "Arthritis": ["Artrit", "Артрит"], "Asthma": ["Astma", "Астма"], "Cancer": ["Saraton", "Рак"],
    "Diabetes": ["Qandli diabet", "Диабет"], "Hypertension": ["Gipertoniya", "Гипертония"], "Obesity": ["Semizlik", "Ожирение"],
    "All conditions": ["Barça kasalliklar", "Все заболевания"], "All Conditions": ["Barça kasalliklar", "всем заболеваниям"],
    "January": ["Yanvar", "Январь"], "February": ["Fevral", "Февраль"], "March": ["Mart", "Март"], "April": ["Aprel", "Апрель"], "May": ["May", "Май"], "June": ["Iyun", "Июнь"],
    "July": ["Iyul", "Июль"], "August": ["Avgust", "Август"], "September": ["Sentyabr", "Сентябрь"], "October": ["Oktyabr", "Октябрь"], "November": ["Noyabr", "Ноябрь"], "December": ["Dekabr", "Декабрь"],
    "Jan": ["Yan", "Янв"], "Feb": ["Fev", "Фев"], "Mar": ["Mar", "Мар"], "Apr": ["Apr", "Апр"], "Jun": ["Iyn", "Июн"], "Jul": ["Iyl", "Июл"],
    "Aug": ["Avg", "Авг"], "Sep": ["Sen", "Сен"], "Oct": ["Okt", "Окт"], "Nov": ["Noy", "Ноя"], "Dec": ["Dek", "Дек"],
    "Monday": ["Du", "Пн"], "Tuesday": ["Se", "Вт"], "Wednesday": ["Çor", "Ср"], "Thursday": ["Pay", "Чт"], "Friday": ["Juma", "Пт"], "Saturday": ["Şan", "Сб"], "Sunday": ["Yak", "Вс"],
    "By Age Group": ["Yoş böyiça", "По возрасту"], "By Blood Group": ["Qon guruhi böyiça", "По группе крови"], "By Med Condition": ["Kasallik böyiça", "По заболеванию"],
    "Age Group": ["Yoş guruhi", "Возрастная группа"], "Blood Group": ["Qon guruhi", "Группа крови"], "Condition": ["Kasallik", "Заболевание"],
    "Female": ["Ayol", "Женщины"], "Male": ["Erkak", "Мужчины"], "Non-binary": ["Boşqa", "Другое"],
    "Total": ["Jami", "Итого"], "Patients": ["Bemorlar", "Пациенты"], "patients": ["bemor", "пациентов"],
    "Day Type": ["Kun turi", "Тип дня"], "Weekday": ["Iş kuni", "Будни"], "Weekend": ["Dam oliş", "Выходные"],
    "Length of Stay": ["Yotiş muddati", "Срок госпитализации"],
    "Short Stay (1-3)": ["Qisqa (1-3)", "Короткий (1-3)"], "Moderate Stay (4-7)": ["Örtaça (4-7)", "Средний (4-7)"],
    "Long Stay (8-14)": ["Uzoq (8-14)", "Долгий (8-14)"], "Extended Stay (15+)": ["Juda uzoq (15+)", "Очень долгий (15+)"],
    "Avg LOS": ["Yotiş muddati", "Срок"], "Avg Billing Amt": ["Örtaça hisob", "Средний счёт"],
    "Currently Viewing Admitted Patients Trend": ["Bemorlar soni dinamikasi", "Динамика числа пациентов"],
    "Currently Viewing Avg Length of Stay Trend": ["Örtaça yotiş muddati dinamikasi", "Динамика срока госпитализации"],
    "Currently Viewing Avg Billing Trend": ["Örtaça hisob dinamikasi", "Динамика среднего счёта"],
    "Elective": ["Rejali", "Плановые"], "Emergency": ["Şoşilinç", "Экстренные"], "Urgent": ["Tezkor", "Срочные"],
    "Admissions by month and weekday": ["Oy va hafta kuni böyiça qabul", "Поступления по месяцам и дням недели"],
    "Total Billing by Length of Stay": ["Yotiş muddati böyiça jami hisob", "Общий счёт по сроку госпитализации"],
    "Insurance Provider": ["Suğurta", "Страховая"],
    "Patients by condition and medication": ["Kasallik va dori böyiça bemorlar", "Пациенты по заболеваниям и лекарствам"],
    "No Data": ["Maʼlumot yöq", "Нет данных"],
    "Yil tanlang": ["Yil tanlang", "Выберите год"],
    "Dashboard yuklanmoqda…": ["Dashboard yuklanmoqda…", "Загрузка дашборда…"],

    // UEFA
    "Overview": ["Umumiy", "Обзор"], "Records": ["Rekordlar", "Рекорды"], "Matchday Center": ["Öyinlar", "Матчи"],
    "Team Timeline": ["Turlar yöli", "Хронология"], "Goals Analysis": ["Gollar tahlili", "Анализ голов"],
    "Final Lineups": ["Final tarkibi", "Составы финала"], "Knockout Bracket": ["Pley-off", "Плей-офф"], "Player Rankings": ["Reyting", "Рейтинг"],
    "All seasons": ["Barça mavsumlar", "Все сезоны"], "all seasons": ["barça mavsumlar", "все сезоны"], "All stages": ["Barça bosqiçlar", "Все стадии"],
    "League phase": ["Liga bosqiçi", "Этап лиги"], "league phase": ["liga bosqiçi", "этап лиги"],
    "Round of 16": ["1/8 final", "1/8 финала"], "Quarter-final": ["Çorak final", "Четвертьфинал"], "Semi-final": ["Yarim final", "Полуфинал"],
    "Final": ["Final", "Финал"], "FINAL": ["FINAL", "ФИНАЛ"], "K/t Play-off": ["Saralaş pley-off", "Стыковые матчи"],
    "Manager": ["Murabbiy", "Тренер"], "Top scorer": ["Töpurar", "Бомбардир"], "Top assist": ["Eng köp assist", "Лучший ассистент"], "Goalkeeper": ["Darvozabon", "Вратарь"],
    "Season in progress": ["Mavsum davom etmoqda", "Сезон продолжается"], "In progress": ["Davom etmoqda", "Идёт"],
    "Total goals": ["Jami gollar", "Всего голов"], "Goals per match": ["Öyin boşiga gol", "Голов за матч"],
    "No previous season": ["Oldingi mavsum yöq", "Нет прошлого сезона"], "UCL titles": ["ÇL kubogi", "титулов ЛЧ"],
    "Season": ["Mavsum", "Сезон"], "Champion": ["Çempion", "Чемпион"], "🏆 Champion": ["🏆 Çempion", "🏆 Чемпион"], "Ballon d'Or": ["Oltin töp", "Золотой мяч"],
    "Champion countries": ["Çempion davlatlar", "Страны-чемпионы"], "titles": ["kuboklar", "титулы"], "Top clubs": ["Eng kuçli klublar", "Лучшие клубы"],
    "Top assists": ["Eng köp assist", "Лучшие ассистенты"], "Top goals": ["Eng köp gol", "Лучшие бомбардиры"], "Top goalscorers": ["Töpurarlar", "Бомбардиры"],
    "No data": ["Maʼlumot yöq", "Нет данных"], "No matches": ["Öyin yöq", "Нет матчей"],
    "Goals": ["Gollar", "Голы"], "No goal details": ["Gol tafsiloti yöq", "Нет данных о голах"],
    "Goal explosion": ["Turlar böyiça gollar", "Голы по турам"], "Most goals": ["Eng köp gol urgan", "Больше всего голов"], "Fewest goals": ["Eng kam gol urgan", "Меньше всего голов"],
    "RIGHT FOOT": ["ÖNG OYOQ", "ПРАВОЙ НОГОЙ"], "LEFT FOOT": ["ÇAP OYOQ", "ЛЕВОЙ НОГОЙ"], "HEADER": ["BOŞ BILAN", "ГОЛОВОЙ"],
    "PENALTY": ["PENALTI", "ПЕНАЛЬТИ"], "OWN GOAL": ["AVTOGOL", "АВТОГОЛ"], "FREE KICK": ["JARIMA ZARBASI", "ШТРАФНОЙ"],
    "Right Foot": ["Öng oyoq", "Правой ногой"], "Left Foot": ["Çap oyoq", "Левой ногой"], "Header": ["Boş bilan", "Головой"],
    "Penalty": ["Penalti", "Пенальти"], "Own Goal": ["Avtogol", "Автогол"], "Free Kick": ["Jarima zarbasi", "Штрафной"],
    "EARLY GOALS (0–15 MIN)": ["ERTA GOLLAR (0–15 DAQ.)", "РАННИЕ ГОЛЫ (0–15 МИН)"],
    "Team standings": ["Turnir jadvali", "Турнирная таблица"], "Club": ["Klub", "Клуб"], "Pts": ["Oçko", "Очки"],
    "GF": ["UG", "МЗ"], "GA": ["ÖG", "МП"], "GD": ["Farq", "РМ"],
    "Goals by minute": ["Daqiqalar böyiça gollar", "Голы по минутам"],
    "Final not played yet": ["Final hali öynalmagan", "Финал ещё не сыгран"],
    "Knockout stage has not started yet": ["Pley-off hali boşlanmagan", "Плей-офф ещё не начался"],
    "League phase matches not found": ["Liga bosqiçi öyinlari topilmadi", "Матчи этапа лиги не найдены"],
    "LEAGUE PHASE TIMELINE": ["LIGA BOSQIÇI XRONOLOGIYASI", "ХРОНОЛОГИЯ ЭТАПА ЛИГИ"],
    "↻ Qayta ko'rsatish": ["↻ Qayta körsatiş", "↻ Повторить"], "⏭ Yakuniy jadval": ["⏭ Yakuniy jadval", "⏭ Итоговая таблица"], "START": ["START", "СТАРТ"]
  };
  // Asli o'zbekcha bo'lgan matnlarning inglizchasi
  const ENGLISH = {
    "Yil tanlang": "Select a year",
    "Dashboard yuklanmoqda…": "Loading dashboard…",
    "↻ Qayta ko'rsatish": "↻ Replay",
    "⏭ Yakuniy jadval": "⏭ Final table"
  };
  // Raqamli matnlar: [qidiruv, inglizcha, o'zbekcha, ruscha]
  const PATTERNS = [
    [/^Pastga aylantiring: (\d+) ta jamoa$/, "Scroll down: $1 clubs", "Pastga aylantiring: $1 ta jamoa", "Прокрутите вниз: клубов $1"],
    [/^(\d+) goals$/, null, "$1 gol", "голов: $1"],
    [/^(\d+) assists$/, null, "$1 assist", "передач: $1"],
    [/^(\d+) saves$/, null, "$1 seyv", "сейвов: $1"],
    [/^(\d+) matches$/, null, "$1 öyin", "матчей: $1"],
    [/^([\d.]+) per match$/, null, "öyin boşiga $1", "$1 за матч"],
    [/^([\d,]+) fans$/, null, "$1 muxlis", "зрителей: $1"],
    [/^(\d+) ROUNDS$/, null, "$1 TUR", "ТУРОВ: $1"],
    [/^compared with (.+)$/, null, "$1 bilan soliştirilgan", "в сравнении с $1"],
    [/^Previous season (.+): (\d+)$/, null, "Oldingi mavsum $1: $2", "Прошлый сезон $1: $2"],
    [/^Ballon d'Or count: (\d+)$/, null, "Oltin töplar soni: $1", "Золотых мячей: $1"],
    [/^assist: (.+)$/, null, "assist: $1", "пас: $1"],
    [/^Coach: (.+)$/, null, "Murabbiy: $1", "Тренер: $1"],
    [/^([↑↓] -?[\d.]+%) Vs (\d+)( ·)?$/, null, "$1 vs $2$3", "$1 к $2$3"]
  ];
  // Kasallik tavsiflari (boshlanishi bo'yicha)
  const LONG = [
    ["Hypertension, or high", "Gipertoniya — qon tomirlari devoriga bosimning doimiy yuqori bölişi. Yurak kasalligi va insult xavfini oşiradi.", "Гипертония — постоянно повышенное давление крови на стенки артерий. Увеличивает риск болезней сердца и инсульта."],
    ["Cancer is a disease", "Saraton — ğayritabiiy hujayralar nazoratsiz köpayib, tananing boşqa qismlariga tarqalişi mumkin bölgan kasallik.", "Рак — болезнь, при которой аномальные клетки бесконтрольно растут и могут распространяться по организму."],
    ["Asthma is a chronic", "Astma — nafas yöllari yalliğlanib torayadigan surunkali kasallik: nafas qisişi, yötal va xirillaş kuzatiladi.", "Астма — хроническое воспаление и сужение дыхательных путей, вызывающее одышку, кашель и хрипы."],
    ["Diabetes is a chronic", "Qandli diabet — organizm insulinni yetarli işlab çiqarmaydigan yoki işlata olmaydigan surunkali kasallik.", "Диабет — хроническое состояние, при котором организм не вырабатывает достаточно инсулина или не может его использовать."],
    ["Obesity is a condition", "Semizlik — tanada ortiqça yoğ töplanişi. Yurak kasalligi, diabet va qon bosimi xavfini oşiradi.", "Ожирение — избыток жира в организме, повышающий риск болезней сердца, диабета и гипертонии."],
    ["Arthritis is a condition", "Artrit — böğimlarda yalliğlaniş, oğriq va qotişni keltirib çiqaradigan kasallik.", "Артрит — воспаление суставов, вызывающее боль и скованность движений."]
  ];

  const at = lang === "uz" ? 0 : 1;
  function translate(text) {
    if (lang === "en") {
      if (ENGLISH[text]) return ENGLISH[text];
    } else {
      if (Object.hasOwn(WORDS, text)) return WORDS[text][at];
      const long = LONG.find(l => text.startsWith(l[0]));
      if (long) return long[at + 1];
    }
    for (const [re, en, uz, ru] of PATTERNS) {
      const to = { en, uz, ru }[lang];
      if (to && re.test(text)) return text.replace(re, to);
    }
    if (lang === "en") return text;

    let m;
    if (text.includes(" · ")) return text.split(" · ").map(translate).join(" · ");
    if ((m = text.match(/^Total Billing Accumulated by (.+)$/))) return (at ? "Общий счёт по: " : "Jami hisob: ") + translate(m[1]);
    if ((m = text.match(/^Total Billing: (.+)$/))) return (at ? "Общий счёт: " : "Jami hisob: ") + m[1];
    if ((m = text.match(/^(.+?) ([\d.]+%)$/)) && WORDS[m[1]]) return WORDS[m[1]][at] + " " + m[2];
    if ((m = text.match(/^(.+?)(, .+)?: (\$?[\d.,KMB]+)$/)) && WORDS[m[1]]) return WORDS[m[1]][at] + (m[2] ? ", " + translate(m[2].slice(2)) : "") + ": " + m[3];
    return text;
  }
  function apply(root) {
    const walker = document.createTreeWalker(root, NodeFilter.SHOW_TEXT);
    const nodes = root.nodeType === Node.TEXT_NODE ? [root] : [];
    while (walker.nextNode()) nodes.push(walker.currentNode);
    nodes.forEach(node => {
      if (node.parentElement && /^(SCRIPT|STYLE)$/.test(node.parentElement.tagName)) return;
      const raw = node.nodeValue, text = raw.trim();
      if (!text) return;
      const out = translate(text);
      if (out !== text) node.nodeValue = raw.replace(text, () => out);
    });
  }
  apply(document.body);
  new MutationObserver(list => list.forEach(m => m.addedNodes.forEach(apply))).observe(document.body, { childList: true, subtree: true });
})();
