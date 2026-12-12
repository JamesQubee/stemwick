// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'strings.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class StringsRu extends Strings {
  StringsRu([String locale = 'ru']) : super(locale);

  @override
  String get navBouquet => 'Букет';

  @override
  String get navWeekly => 'Подписка';

  @override
  String get navClasses => 'Уроки';

  @override
  String get navOrders => 'Заказы';

  @override
  String get lab => 'Проверка оплаты';

  @override
  String get language => 'Язык';

  @override
  String get close => 'Закрыть';

  @override
  String get back => 'Назад';

  @override
  String get retry => 'Повторить';

  @override
  String get cancel => 'Отмена';

  @override
  String get offlineTitle => 'Нет связи';

  @override
  String get offlineBody => 'Магазин не отвечает. Проверьте интернет и попробуйте ещё раз.';

  @override
  String get loading => 'Загрузка';

  @override
  String get regionEu => 'Европа';

  @override
  String get regionUs => 'США';

  @override
  String get regionRu => 'Россия';

  @override
  String get regionVn => 'Вьетнам';

  @override
  String get regionTitle => 'Откуда вы платите?';

  @override
  String get regionHint => 'От страны зависят валюта и способы оплаты.';

  @override
  String get stemPeony => 'Пион';

  @override
  String get stemTulip => 'Тюльпан';

  @override
  String get stemAnemone => 'Анемон';

  @override
  String get stemChamomile => 'Ромашка';

  @override
  String get stemLavender => 'Лаванда';

  @override
  String get stemEucalyptus => 'Эвкалипт';

  @override
  String get presetGarden => 'Сад';

  @override
  String get presetNoon => 'Полдень';

  @override
  String get presetDusk => 'Сумерки';

  @override
  String get presetMeadow => 'Луг';

  @override
  String addStem(String name, String price) {
    return 'Добавить: $name, $price';
  }

  @override
  String removeStem(String name) {
    return 'Убрать: $name';
  }

  @override
  String stemCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n стеблей',
      few: '$n стебля',
      one: '$n стебель',
      zero: 'Ваза пустая',
    );
    return '$_temp0';
  }

  @override
  String get builderHint => 'Нажмите на цветок или перетащите его в вазу';

  @override
  String get builderFull => 'В вазу больше не поместится';

  @override
  String get withDelivery => 'с упаковкой и доставкой';

  @override
  String get toCheckout => 'Оформить';

  @override
  String get checkoutTitle => 'Ваш заказ';

  @override
  String get lineWrap => 'Упаковка';

  @override
  String get lineDelivery => 'Доставка';

  @override
  String get linePlanS => 'Подписка, малый букет';

  @override
  String get linePlanM => 'Подписка, средний букет';

  @override
  String get linePlanL => 'Подписка, большой букет';

  @override
  String get total => 'Итого';

  @override
  String get whenTitle => 'Когда привезти';

  @override
  String get today => 'Сегодня';

  @override
  String get tomorrow => 'Завтра';

  @override
  String slotHours(int from, int to) {
    return '$from:00–$to:00';
  }

  @override
  String get noteTitle => 'Открытка';

  @override
  String get noteHint => 'Текст для открытки, если нужна';

  @override
  String get paperTitle => 'Бумага';

  @override
  String get ribbonTitle => 'Лента';

  @override
  String get paperKraft => 'Крафт';

  @override
  String get paperIvory => 'Молочная';

  @override
  String get paperSage => 'Шалфей';

  @override
  String get paperNight => 'Ночная';

  @override
  String get ribbonRaspberry => 'Малиновая';

  @override
  String get ribbonHoney => 'Медовая';

  @override
  String get ribbonIris => 'Ирис';

  @override
  String get ribbonLinen => 'Льняная';

  @override
  String get payTitle => 'Как оплатить';

  @override
  String get methodCard => 'Банковская карта';

  @override
  String get methodIdeal => 'iDEAL';

  @override
  String get methodBancontact => 'Bancontact';

  @override
  String get methodKlarna => 'Klarna, оплата позже';

  @override
  String get methodSbp => 'СБП, по QR-коду';

  @override
  String get methodVietqr => 'VietQR, перевод из банка';

  @override
  String get tagTest => 'тестовый режим';

  @override
  String get tagSimulator => 'симулятор';

  @override
  String payAmount(String price) {
    return 'Оплатить $price';
  }

  @override
  String holdAmount(String price) {
    return 'Удержать $price';
  }

  @override
  String get slotGone => 'Это время доставки уже прошло. Мы выбрали ближайшее, проверьте его.';

  @override
  String priceChanged(String price) {
    return 'Цена изменилась: $price. Проверьте заказ ещё раз.';
  }

  @override
  String orderNumber(int n) {
    return 'Заказ SW-$n';
  }

  @override
  String get startingTitle => 'Открываем оплату';

  @override
  String startingRetry(int n) {
    return 'Связь прервалась. Спрашиваем ещё раз, попытка $n. Дважды деньги не спишутся.';
  }

  @override
  String get waitingTitle => 'Ждём оплату';

  @override
  String get waitingClosed => 'Окно оплаты закрыто. Заказ сохранён, продолжить можно в любой момент.';

  @override
  String get continuePayment => 'Продолжить оплату';

  @override
  String get otherMethod => 'Выбрать другой способ';

  @override
  String get confirmingTitle => 'Уточняем у банка';

  @override
  String get confirmingBody => 'Обычно это занимает несколько секунд.';

  @override
  String get confirmingOffline => 'Нет связи. С оплатой всё в порядке, продолжаем спрашивать.';

  @override
  String get paidTitle => 'Оплачено. Заворачиваем букет';

  @override
  String paidBody(String when) {
    return 'Привезём $when.';
  }

  @override
  String get authorizedTitle => 'Место за вами';

  @override
  String authorizedBody(String price) {
    return '$price удержаны на карте, но не списаны. Если отменить за сутки и раньше, банк вернёт их сам.';
  }

  @override
  String depositPaidBody(String price) {
    return 'Депозит $price оплачен. Если отменить за сутки и раньше, он вернётся.';
  }

  @override
  String get planPaidTitle => 'Первый букет оплачен';

  @override
  String get planPaidBody => 'Дата следующего списания видна в подписке.';

  @override
  String get failedTitle => 'Оплата не прошла';

  @override
  String get failedBody => 'Деньги не списаны. Букет сохранён.';

  @override
  String get declineGeneric => 'Банк отклонил карту без объяснения. Обычно помогает другая карта.';

  @override
  String get declineFunds => 'На счёте недостаточно денег.';

  @override
  String get declineExpired => 'Срок действия карты истёк.';

  @override
  String get declineCvc => 'Неверный код на обороте карты.';

  @override
  String get declineAuth => 'Банк не смог подтвердить, что платите вы.';

  @override
  String get tryAgain => 'Попробовать ещё раз';

  @override
  String get expiredTitle => 'Срок кода истёк';

  @override
  String get expiredBody => 'Ничего не списано. Чтобы продолжить, получите новый код.';

  @override
  String get canceledTitle => 'Эта попытка закрыта';

  @override
  String get canceledBody => 'Заказ ещё открыт, выберите способ оплаты.';

  @override
  String get surplusTitle => 'Оплата пришла поздно, и мы её вернули';

  @override
  String surplusBody(String price) {
    return '$price отправлены туда, откуда пришли.';
  }

  @override
  String get surplusGoing => 'Оплата пришла поздно. Возвращаем её';

  @override
  String surplusGoingBody(String price) {
    return '$price уже в пути обратно. Делать ничего не нужно.';
  }

  @override
  String get brokenTitle => 'Результат пока неизвестен';

  @override
  String get brokenBody =>
      'Связь слишком слабая. Не платите повторно: вернётся интернет, нажмите «Повторить», и мы найдём эту оплату.';

  @override
  String get refusedTitle => 'Этот заказ нельзя оплатить';

  @override
  String get refusedClosed => 'Он уже оплачен или отменён.';

  @override
  String get refusedUnderway => 'Банк ещё обрабатывает прошлую оплату. Дождитесь его ответа.';

  @override
  String refusedOther(String code) {
    return 'Платёжная компания отклонила запрос ($code).';
  }

  @override
  String get returnedTitle => 'Деньги возвращаются';

  @override
  String get returnedPartTitle => 'Часть денег возвращается';

  @override
  String returnedBody(String price, String total) {
    return 'Возвращено $price из $total.';
  }

  @override
  String get bookingCanceledTitle => 'Запись отменена';

  @override
  String get bookingCanceledBody => 'Депозит снова свободен.';

  @override
  String get qrTitle => 'Отсканируйте в приложении банка';

  @override
  String get qrPhone => 'Наведите камеру телефона на код: откроется учебный банк, а букет здесь отзовётся на оплату.';

  @override
  String get qrSame => 'Платите с этого телефона?';

  @override
  String get qrOpen => 'Открыть демо-банк';

  @override
  String qrLeft(String time) {
    return 'Код действует $time';
  }

  @override
  String get qrCopy => 'Скопировать код';

  @override
  String get qrCopied => 'Скопировано';

  @override
  String get simTitle => 'Учебная карта';

  @override
  String get simBody =>
      'На этом сервере нет ключа Stripe, поэтому вместо него работает симулятор. Выберите, как ответит банк.';

  @override
  String get simGood => 'Банк одобрит';

  @override
  String get simDeclined => 'Банк откажет';

  @override
  String get simChallenge => 'Банк попросит подтвердить';

  @override
  String get simCode => 'Введите код из СМС: 1 2 3 4';

  @override
  String get simConfirm => 'Подтвердить';

  @override
  String get secureTitle => '3-D Secure';

  @override
  String get testCards => 'Тестовые карты Stripe';

  @override
  String get testCardsHint => 'Любая будущая дата и любой код.';

  @override
  String get receipt => 'Чек';

  @override
  String get refundTitle => 'Что-то не так с цветами?';

  @override
  String get refundBody => 'Выберите цветок, который приехал повреждённым. Деньги за него вернутся сразу.';

  @override
  String refundOne(String price) {
    return 'Вернуть $price';
  }

  @override
  String get refundAll => 'Вернуть весь заказ';

  @override
  String get refundAlready => 'Деньги за это уже вернули.';

  @override
  String get refundUnderway => 'Возврат уже в пути.';

  @override
  String refundDone(String price) {
    return 'Возвращено $price';
  }

  @override
  String get historyTitle => 'Что происходило';

  @override
  String get ordersTitle => 'Заказы';

  @override
  String get ordersEmptyTitle => 'Заказов пока нет';

  @override
  String get ordersEmptyBody => 'Соберите букет, и он появится здесь вместе со всей историей оплаты.';

  @override
  String get ordersEmptyAction => 'К вазе';

  @override
  String get statusOpen => 'Не оплачен';

  @override
  String get statusConfirmed => 'Оплачен';

  @override
  String get statusHeld => 'Депозит удержан';

  @override
  String get statusPart => 'Частично возвращён';

  @override
  String get statusRefunded => 'Возвращён';

  @override
  String get receiptReturned => 'Возвращено';

  @override
  String get statusCanceled => 'Отменён';

  @override
  String get plansTitle => 'Цветы каждую неделю';

  @override
  String get plansBody =>
      'Флорист выбирает лучшее на этой неделе. Пропустить, поставить на паузу или отменить можно в любой момент.';

  @override
  String get planS => 'Малый';

  @override
  String get planM => 'Средний';

  @override
  String get planL => 'Большой';

  @override
  String planStems(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n стеблей',
      few: '$n стебля',
      one: '$n стебель',
    );
    return '$_temp0';
  }

  @override
  String get howOften => 'Как часто';

  @override
  String get every1 => 'Каждую неделю';

  @override
  String get every2 => 'Раз в 2 недели';

  @override
  String get every4 => 'Раз в 4 недели';

  @override
  String planPrice(String price) {
    return '$price за доставку';
  }

  @override
  String subscribe(String price) {
    return 'Подписаться за $price';
  }

  @override
  String get plansNotHere =>
      'Для подписки нужна карта, с которой можно списывать повторно. СБП и VietQR так не умеют, поэтому подписка продаётся в евро и долларах.';

  @override
  String get showInEuro => 'Показать цены в евро';

  @override
  String get planActive => 'Активна';

  @override
  String get planPastDue => 'Оплата просрочена';

  @override
  String get planPaused => 'На паузе';

  @override
  String get planCanceled => 'Отменена';

  @override
  String get planIncomplete => 'Ждёт первой оплаты';

  @override
  String get planNext => 'Следующий букет и списание';

  @override
  String get planCard => 'Карта';

  @override
  String get planSkip => 'Пропустить букет';

  @override
  String get planSkipped => 'Букет пропущен';

  @override
  String get planPause => 'Пауза';

  @override
  String get planResume => 'Возобновить';

  @override
  String get planCancel => 'Отменить подписку';

  @override
  String get planCancelSure => 'Отменить подписку? Больше ничего не спишется.';

  @override
  String get planCancelYes => 'Да, отменить';

  @override
  String get planKeep => 'Оставить';

  @override
  String get graceTitle => 'Карта не сработала, но цветы приедут';

  @override
  String graceBody(String price) {
    return 'Не удалось списать $price. Оплатите другой картой, и подписка продолжится как раньше.';
  }

  @override
  String gracePay(String price) {
    return 'Оплатить $price другой картой';
  }

  @override
  String get bills => 'Списания';

  @override
  String get billPaid => 'оплачено';

  @override
  String get billFailed => 'не прошло';

  @override
  String get planLabTitle => 'Машина времени';

  @override
  String get planLabBody =>
      'Подписка живёт по тестовым часам Stripe. Переведите их к следующему списанию и посмотрите, что будет.';

  @override
  String get planLabSim =>
      'Подписка живёт по часам симулятора. Переведите их к следующему списанию и посмотрите, что будет.';

  @override
  String get planJump => 'К следующему списанию';

  @override
  String get planBreakCard => 'Сломать карту';

  @override
  String get planCardBroken => 'Списание не пройдёт';

  @override
  String get planOpen => 'К подписке';

  @override
  String get planBusy => 'Часы переводятся';

  @override
  String get newPlan => 'Новая подписка';

  @override
  String get classesTitle => 'Учимся за нашим столом';

  @override
  String get classesBody => 'Выберите место. Мы держим его 10 минут, пока вы платите.';

  @override
  String get classSpring => 'Весенний букет';

  @override
  String get classTable => 'Цветы на стол';

  @override
  String get classWreath => 'Венок на дверь';

  @override
  String get classAboutSpring => 'Два часа, восемь гостей, букет домой';

  @override
  String get classAboutTable => 'Полтора часа, шесть гостей, низкая композиция';

  @override
  String get classAboutWreath => 'Два с половиной часа, восемь гостей, сухоцветы';

  @override
  String seatsLeft(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n мест',
      few: '$n места',
      one: '$n место',
      zero: 'мест нет',
    );
    return '$_temp0';
  }

  @override
  String seatFree(int n) {
    return 'Место $n, свободно';
  }

  @override
  String seatTaken(int n, String name) {
    return 'Место $n, занято: $name';
  }

  @override
  String seatMine(int n) {
    return 'Место $n, ваше';
  }

  @override
  String seatHeld(int n) {
    return 'Место $n, за него сейчас платят';
  }

  @override
  String get seatPick => 'Выберите свободное место за столом';

  @override
  String seatKept(int n, String time) {
    return 'Место $n держим для вас ещё $time';
  }

  @override
  String get seatLost => 'Время вышло, место снова свободно';

  @override
  String get seatTakenNow => 'Кто-то успел раньше. Выберите другое место.';

  @override
  String get deposit => 'Депозит';

  @override
  String fullPrice(String price) {
    return '$price оплачиваются на занятии';
  }

  @override
  String depositHold(String price) {
    return 'Удержать депозит $price';
  }

  @override
  String depositPay(String price) {
    return 'Оплатить депозит $price';
  }

  @override
  String bookedSeat(int n) {
    return 'Ваше место: $n';
  }

  @override
  String get cancelBooking => 'Отменить запись';

  @override
  String get depositBack => 'Запись отменена, депозит возвращён';

  @override
  String get depositKept => 'Запись отменена позже чем за сутки, депозит остаётся у мастерской';

  @override
  String get labTitle => 'Проверка оплаты';

  @override
  String get labIntro => 'Сломайте оплату и следите за тремя числами. Они всегда должны сходиться.';

  @override
  String get labOrders => 'заказов оплачено';

  @override
  String get labCharges => 'списаний';

  @override
  String get labDifference => 'разница';

  @override
  String get labScenarios => 'Аварии';

  @override
  String get labPlayAll => 'Запустить все 11';

  @override
  String labPlaying(int i, int n) {
    return '$i из $n';
  }

  @override
  String get labPlay => 'Запустить';

  @override
  String get labPassed => 'Пройдено';

  @override
  String get labFailed => 'Не пройдено';

  @override
  String get labRunning => 'Идёт';

  @override
  String get labFeed => 'Что видит сервер';

  @override
  String get labFeedEmpty => 'Здесь появляется каждый шаг оплаты: запросы, ответы банка, вебхуки.';

  @override
  String get labFaults => 'Сломать вашу следующую оплату';

  @override
  String get faultDrop => 'Потерять ответ на «Оплатить»';

  @override
  String get faultDelay => 'Задержать вебхук на 8 с';

  @override
  String get faultRepeat => 'Прислать вебхук 5 раз';

  @override
  String get faultLose => 'Потерять вебхук';

  @override
  String get faultArmed => 'Готово. Теперь оплатите что-нибудь.';

  @override
  String labBooks(String shop, String ledger, String bank) {
    return 'Магазин $shop · учёт $ledger · банк $bank';
  }

  @override
  String get scLostAnswer => 'Ответ потерялся';

  @override
  String get scLostAnswerD => 'Сервер принял запрос, но телефон не получил ответа и спрашивает снова.';

  @override
  String get scThreeDs => 'Закрыли окно банка';

  @override
  String get scThreeDsD => 'Покупатель закрывает 3-D Secure и платит со второй попытки.';

  @override
  String get scDeclined => 'Отказ, потом оплата';

  @override
  String get scDeclinedD => 'Букет переживает отказ, другая карта его оплачивает.';

  @override
  String get scKilled => 'Приложение закрыли во время оплаты';

  @override
  String get scKilledD => 'Вебхук тоже потерян. Приложение узнаёт результат при следующем запуске.';

  @override
  String get scLate => 'Вебхук опоздал';

  @override
  String get scLateD => 'Сервер сам спрашивает банк, опоздавшее сообщение ничего не меняет.';

  @override
  String get scStorm => 'Шквал вебхуков';

  @override
  String get scStormD => 'Каждый приходит пять раз, потом все ещё раз в обратном порядке.';

  @override
  String get scPrice => 'Подмена цены в запросе';

  @override
  String get scPriceD => 'Девять пионов за 1 евро: сервер отказывает.';

  @override
  String get scSeat => 'Два человека, одно место';

  @override
  String get scSeatD => 'Двадцать нажатий в один момент, место получает ровно один.';

  @override
  String get scRenewal => 'Продление не прошло';

  @override
  String get scRenewalD => 'Проходит неделя, карта не срабатывает, новая карта чинит подписку.';

  @override
  String get scExpired => 'Оплата после срока QR-кода';

  @override
  String get scExpiredD => 'Деньги приходят поздно и сами возвращаются.';

  @override
  String get scPartial => 'Частичный возврат';

  @override
  String get scPartialD => 'Два быстрых нажатия на «Вернуть» возвращают деньги один раз.';

  @override
  String get srcApp => 'приложение';

  @override
  String get srcServer => 'сервер';

  @override
  String get srcProvider => 'платёжная система';

  @override
  String get srcWebhook => 'вебхук';

  @override
  String get srcLab => 'авария';

  @override
  String evOrderCreated(String price) {
    return 'Создан заказ на $price';
  }

  @override
  String evPaymentStarted(String method) {
    return 'Начата оплата: $method';
  }

  @override
  String get evRequestRepeated => 'Тот же запрос ещё раз, вернули ту же оплату';

  @override
  String get evPaymentOpened => 'Оплата открыта в платёжной системе';

  @override
  String get evPaymentRefused => 'Платёжная система отказала';

  @override
  String evWebhookReceived(String event) {
    return 'Пришло сообщение: $event';
  }

  @override
  String evWebhookRepeated(int n) {
    return 'То же сообщение, копия $n. Пропускаем';
  }

  @override
  String evWebhookDelayed(int s) {
    return 'Сообщение задержано на $s с';
  }

  @override
  String get evWebhookLost => 'Сообщение потерялось';

  @override
  String get evWebhookProcessed => 'Сообщение обработано';

  @override
  String get evNothingNew => 'Сообщение обработано, нового в нём нет';

  @override
  String get evProviderAsked => 'Сервер сам спросил банк';

  @override
  String get evAnswerLost => 'Ответ не дошёл до телефона';

  @override
  String get evAppKilled => 'Приложение закрыто';

  @override
  String get evPaymentClosed => 'Попытка закрыта';

  @override
  String evRefundAsked(String price) {
    return 'Запрошен возврат: $price';
  }

  @override
  String evRefundDone(String price) {
    return 'Возвращено: $price';
  }

  @override
  String get evSurplusReturned => 'Лишняя оплата возвращена автоматически';

  @override
  String get evDepositReleased => 'Депозит отпущен';

  @override
  String get evDepositTaken => 'Депозит списан';

  @override
  String evPlanChanged(String from, String to) {
    return 'Подписка: $from → $to';
  }

  @override
  String evPlanRenewed(String price) {
    return 'Продление списано: $price';
  }

  @override
  String evPlanFailed(String price) {
    return 'Продление не прошло: $price';
  }

  @override
  String get evClockMoved => 'Часы переведены к следующему списанию';

  @override
  String get evPlanSkip => 'Покупатель пропустил доставку';

  @override
  String get evPlanPause => 'Покупатель поставил подписку на паузу';

  @override
  String get evPlanResume => 'Покупатель возобновил подписку';

  @override
  String get evPlanCancel => 'Покупатель отменил подписку';

  @override
  String get stCreated => 'открыта';

  @override
  String get stAction => 'ждёт покупателя';

  @override
  String get stProcessing => 'в обработке';

  @override
  String get stAuthorized => 'удержана';

  @override
  String get stPaid => 'оплачена';

  @override
  String get stPartRefunded => 'частично возвращена';

  @override
  String get stRefunded => 'возвращена';

  @override
  String get stFailed => 'отклонена';

  @override
  String get stCanceled => 'закрыта';

  @override
  String get stExpired => 'просрочена';

  @override
  String get aboutDemo => 'Демо. Денег здесь нет: Stripe в тестовом режиме, СБП и VietQR на симуляторах.';
}
