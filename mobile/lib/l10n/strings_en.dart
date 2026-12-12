// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'strings.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class StringsEn extends Strings {
  StringsEn([String locale = 'en']) : super(locale);

  @override
  String get navBouquet => 'Bouquet';

  @override
  String get navWeekly => 'Weekly';

  @override
  String get navClasses => 'Classes';

  @override
  String get navOrders => 'Orders';

  @override
  String get lab => 'Payment lab';

  @override
  String get language => 'Language';

  @override
  String get close => 'Close';

  @override
  String get back => 'Back';

  @override
  String get retry => 'Try again';

  @override
  String get cancel => 'Cancel';

  @override
  String get offlineTitle => 'No connection';

  @override
  String get offlineBody => 'The shop does not answer. Check the connection and try again.';

  @override
  String get loading => 'Loading';

  @override
  String get regionEu => 'Europe';

  @override
  String get regionUs => 'USA';

  @override
  String get regionRu => 'Russia';

  @override
  String get regionVn => 'Vietnam';

  @override
  String get regionTitle => 'Where are you paying from?';

  @override
  String get regionHint => 'Currency and ways to pay depend on the country.';

  @override
  String get stemPeony => 'Peony';

  @override
  String get stemTulip => 'Tulip';

  @override
  String get stemAnemone => 'Anemone';

  @override
  String get stemChamomile => 'Chamomile';

  @override
  String get stemLavender => 'Lavender';

  @override
  String get stemEucalyptus => 'Eucalyptus';

  @override
  String get presetGarden => 'Garden';

  @override
  String get presetNoon => 'Noon';

  @override
  String get presetDusk => 'Dusk';

  @override
  String get presetMeadow => 'Meadow';

  @override
  String addStem(String name, String price) {
    return 'Add: $name, $price';
  }

  @override
  String removeStem(String name) {
    return 'Remove: $name';
  }

  @override
  String stemCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n stems',
      one: '1 stem',
      zero: 'The vase is empty',
    );
    return '$_temp0';
  }

  @override
  String get builderHint => 'Tap a flower or drag it into the vase';

  @override
  String get builderFull => 'The vase is full';

  @override
  String get withDelivery => 'with wrapping and delivery';

  @override
  String get toCheckout => 'Checkout';

  @override
  String get checkoutTitle => 'Your order';

  @override
  String get lineWrap => 'Wrapping';

  @override
  String get lineDelivery => 'Delivery';

  @override
  String get linePlanS => 'Weekly flowers, small';

  @override
  String get linePlanM => 'Weekly flowers, medium';

  @override
  String get linePlanL => 'Weekly flowers, large';

  @override
  String get total => 'Total';

  @override
  String get whenTitle => 'When to deliver';

  @override
  String get today => 'Today';

  @override
  String get tomorrow => 'Tomorrow';

  @override
  String slotHours(int from, int to) {
    return '$from:00–$to:00';
  }

  @override
  String get noteTitle => 'Card';

  @override
  String get noteHint => 'Text for the card, if you like';

  @override
  String get paperTitle => 'Paper';

  @override
  String get ribbonTitle => 'Ribbon';

  @override
  String get paperKraft => 'Kraft';

  @override
  String get paperIvory => 'Ivory';

  @override
  String get paperSage => 'Sage';

  @override
  String get paperNight => 'Night blue';

  @override
  String get ribbonRaspberry => 'Raspberry';

  @override
  String get ribbonHoney => 'Honey';

  @override
  String get ribbonIris => 'Iris';

  @override
  String get ribbonLinen => 'Linen';

  @override
  String get payTitle => 'How to pay';

  @override
  String get methodCard => 'Bank card';

  @override
  String get methodIdeal => 'iDEAL';

  @override
  String get methodBancontact => 'Bancontact';

  @override
  String get methodKlarna => 'Klarna, pay later';

  @override
  String get methodSbp => 'SBP, bank transfer by QR';

  @override
  String get methodVietqr => 'VietQR, bank transfer';

  @override
  String get tagTest => 'test mode';

  @override
  String get tagSimulator => 'simulator';

  @override
  String payAmount(String price) {
    return 'Pay $price';
  }

  @override
  String holdAmount(String price) {
    return 'Hold $price';
  }

  @override
  String get slotGone => 'That delivery time has passed. We picked the next one, please check it.';

  @override
  String priceChanged(String price) {
    return 'The price has changed to $price. Please check the order again.';
  }

  @override
  String orderNumber(int n) {
    return 'Order SW-$n';
  }

  @override
  String get startingTitle => 'Opening the payment';

  @override
  String startingRetry(int n) {
    return 'Connection lost. Asking again, attempt $n. You will not be charged twice.';
  }

  @override
  String get waitingTitle => 'Waiting for the payment';

  @override
  String get waitingClosed => 'The payment window is closed. The order is kept, you can go on at any time.';

  @override
  String get continuePayment => 'Continue';

  @override
  String get otherMethod => 'Another way to pay';

  @override
  String get confirmingTitle => 'Checking with the bank';

  @override
  String get confirmingBody => 'This usually takes a few seconds.';

  @override
  String get confirmingOffline => 'No connection. The payment is safe, we keep asking.';

  @override
  String get paidTitle => 'Paid. Wrapping your bouquet';

  @override
  String paidBody(String when) {
    return 'We deliver $when.';
  }

  @override
  String get authorizedTitle => 'The seat is yours';

  @override
  String authorizedBody(String price) {
    return '$price is held on your card, not charged. Cancel at least 24 hours before and the bank releases it.';
  }

  @override
  String depositPaidBody(String price) {
    return 'The deposit of $price is paid. Cancel at least 24 hours before and it comes back.';
  }

  @override
  String get planPaidTitle => 'The first bouquet is paid';

  @override
  String get planPaidBody => 'The next charge is in your subscription.';

  @override
  String get failedTitle => 'The payment did not go through';

  @override
  String get failedBody => 'No money was taken. The bouquet is kept.';

  @override
  String get declineGeneric => 'The bank refused the card without a reason. Another card usually helps.';

  @override
  String get declineFunds => 'There is not enough money on the account.';

  @override
  String get declineExpired => 'The card has expired.';

  @override
  String get declineCvc => 'The security code is wrong.';

  @override
  String get declineAuth => 'The bank could not confirm that it is you.';

  @override
  String get tryAgain => 'Pay again';

  @override
  String get expiredTitle => 'The code has expired';

  @override
  String get expiredBody => 'Nothing was charged. Get a new code to go on.';

  @override
  String get canceledTitle => 'This attempt is closed';

  @override
  String get canceledBody => 'The order is still open, choose a way to pay.';

  @override
  String get surplusTitle => 'This payment came too late, so we returned it';

  @override
  String surplusBody(String price) {
    return '$price went back to where it came from.';
  }

  @override
  String get surplusGoing => 'This payment came too late. We are returning it';

  @override
  String surplusGoingBody(String price) {
    return '$price is on its way back. You do not have to do anything.';
  }

  @override
  String get brokenTitle => 'We do not know the result yet';

  @override
  String get brokenBody =>
      'The connection is too weak. Do not pay again: continue when it is back, and we will find this payment.';

  @override
  String get refusedTitle => 'This order cannot be paid';

  @override
  String get refusedClosed => 'It is already paid or canceled.';

  @override
  String get refusedUnderway => 'The bank is still working on your last payment. Please wait for its answer.';

  @override
  String refusedOther(String code) {
    return 'The payment company refused the request ($code).';
  }

  @override
  String get returnedTitle => 'The money is on its way back';

  @override
  String get returnedPartTitle => 'Part of the money is on its way back';

  @override
  String returnedBody(String price, String total) {
    return '$price of $total returned.';
  }

  @override
  String get bookingCanceledTitle => 'The booking is canceled';

  @override
  String get bookingCanceledBody => 'The deposit is released.';

  @override
  String get qrTitle => 'Scan with your bank app';

  @override
  String get qrPhone => 'Point a phone camera at the code: a pretend bank opens, and the bouquet here reacts to it.';

  @override
  String get qrSame => 'Paying from this phone?';

  @override
  String get qrOpen => 'Open the demo bank';

  @override
  String qrLeft(String time) {
    return 'Valid for $time';
  }

  @override
  String get qrCopy => 'Copy the code';

  @override
  String get qrCopied => 'Copied';

  @override
  String get simTitle => 'Card stand-in';

  @override
  String get simBody =>
      'No Stripe key is set on this server, so a simulator takes its place. Choose how the bank answers.';

  @override
  String get simGood => 'The bank approves';

  @override
  String get simDeclined => 'The bank refuses';

  @override
  String get simChallenge => 'The bank asks to confirm';

  @override
  String get simCode => 'Enter the code from the text message: 1 2 3 4';

  @override
  String get simConfirm => 'Confirm';

  @override
  String get secureTitle => '3-D Secure';

  @override
  String get testCards => 'Stripe test cards';

  @override
  String get testCardsHint => 'Any date in the future, any code.';

  @override
  String get receipt => 'Receipt';

  @override
  String get refundTitle => 'Is something wrong with the flowers?';

  @override
  String get refundBody => 'Choose the stem that arrived damaged. The money for it goes back at once.';

  @override
  String refundOne(String price) {
    return 'Return $price';
  }

  @override
  String get refundAll => 'Return the whole order';

  @override
  String get refundAlready => 'The money for this has already been returned.';

  @override
  String get refundUnderway => 'The refund is already on its way.';

  @override
  String refundDone(String price) {
    return '$price returned';
  }

  @override
  String get historyTitle => 'What happened';

  @override
  String get ordersTitle => 'Orders';

  @override
  String get ordersEmptyTitle => 'No orders yet';

  @override
  String get ordersEmptyBody => 'Put a bouquet together, and it will appear here with its whole payment history.';

  @override
  String get ordersEmptyAction => 'To the vase';

  @override
  String get statusOpen => 'Not paid';

  @override
  String get statusConfirmed => 'Paid';

  @override
  String get statusHeld => 'Deposit held';

  @override
  String get statusPart => 'Partly returned';

  @override
  String get statusRefunded => 'Returned';

  @override
  String get receiptReturned => 'Returned';

  @override
  String get statusCanceled => 'Canceled';

  @override
  String get plansTitle => 'Flowers every week';

  @override
  String get plansBody => 'The florist chooses what is best this week. Skip, pause or stop at any time.';

  @override
  String get planS => 'Small';

  @override
  String get planM => 'Medium';

  @override
  String get planL => 'Large';

  @override
  String planStems(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n stems', one: '1 stem');
    return '$_temp0';
  }

  @override
  String get howOften => 'How often';

  @override
  String get every1 => 'Every week';

  @override
  String get every2 => 'Every 2 weeks';

  @override
  String get every4 => 'Every 4 weeks';

  @override
  String planPrice(String price) {
    return '$price per delivery';
  }

  @override
  String subscribe(String price) {
    return 'Subscribe for $price';
  }

  @override
  String get plansNotHere =>
      'Subscriptions need a card that can be charged again. SBP and VietQR cannot do that, so plans are sold in euros and dollars.';

  @override
  String get showInEuro => 'Show prices in euros';

  @override
  String get planActive => 'Active';

  @override
  String get planPastDue => 'Payment overdue';

  @override
  String get planPaused => 'Paused';

  @override
  String get planCanceled => 'Canceled';

  @override
  String get planIncomplete => 'Waiting for the first payment';

  @override
  String get planNext => 'Next bouquet and charge';

  @override
  String get planCard => 'Card';

  @override
  String get planSkip => 'Skip the next one';

  @override
  String get planSkipped => 'Next one skipped';

  @override
  String get planPause => 'Pause';

  @override
  String get planResume => 'Resume';

  @override
  String get planCancel => 'Cancel the subscription';

  @override
  String get planCancelSure => 'Cancel the subscription? Nothing more will be charged.';

  @override
  String get planCancelYes => 'Yes, cancel';

  @override
  String get planKeep => 'Keep it';

  @override
  String get graceTitle => 'The card did not work, the flowers still come';

  @override
  String graceBody(String price) {
    return 'We could not charge $price. Pay with another card, and the subscription goes on as before.';
  }

  @override
  String gracePay(String price) {
    return 'Pay $price with another card';
  }

  @override
  String get bills => 'Charges';

  @override
  String get billPaid => 'paid';

  @override
  String get billFailed => 'failed';

  @override
  String get planLabTitle => 'Time machine';

  @override
  String get planLabBody =>
      'This subscription runs on a Stripe test clock. Move it to the next charge and see what happens.';

  @override
  String get planLabSim =>
      'This subscription runs on the simulator\'s clock. Move it to the next charge and see what happens.';

  @override
  String get planJump => 'Go to the next charge';

  @override
  String get planBreakCard => 'Break the card';

  @override
  String get planCardBroken => 'The next charge will fail';

  @override
  String get planOpen => 'To my subscription';

  @override
  String get planBusy => 'The clock is moving';

  @override
  String get newPlan => 'New subscription';

  @override
  String get classesTitle => 'Learn at our table';

  @override
  String get classesBody => 'Pick a seat. It is kept for you for 10 minutes while you pay.';

  @override
  String get classSpring => 'A spring bouquet';

  @override
  String get classTable => 'Flowers for the table';

  @override
  String get classWreath => 'A wreath for the door';

  @override
  String get classAboutSpring => 'Two hours, eight guests, a bouquet to take home';

  @override
  String get classAboutTable => 'An hour and a half, six guests, a low arrangement';

  @override
  String get classAboutWreath => 'Two and a half hours, eight guests, dried flowers';

  @override
  String seatsLeft(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n seats', one: '1 seat', zero: 'full');
    return '$_temp0';
  }

  @override
  String seatFree(int n) {
    return 'Seat $n, free';
  }

  @override
  String seatTaken(int n, String name) {
    return 'Seat $n, taken by $name';
  }

  @override
  String seatMine(int n) {
    return 'Seat $n, yours';
  }

  @override
  String seatHeld(int n) {
    return 'Seat $n, someone is paying for it';
  }

  @override
  String get seatPick => 'Choose a free seat at the table';

  @override
  String seatKept(int n, String time) {
    return 'Seat $n is kept for you for $time';
  }

  @override
  String get seatLost => 'The time is over, and the seat is free again';

  @override
  String get seatTakenNow => 'Someone was faster. Choose another seat.';

  @override
  String get deposit => 'Deposit';

  @override
  String fullPrice(String price) {
    return '$price is paid at the class';
  }

  @override
  String depositHold(String price) {
    return 'Hold the deposit of $price';
  }

  @override
  String depositPay(String price) {
    return 'Pay the deposit of $price';
  }

  @override
  String bookedSeat(int n) {
    return 'Your seat: $n';
  }

  @override
  String get cancelBooking => 'Cancel the booking';

  @override
  String get depositBack => 'Booking canceled, the deposit is released';

  @override
  String get depositKept => 'Booking canceled less than 24 hours before, the deposit is kept';

  @override
  String get labTitle => 'Payment lab';

  @override
  String get labIntro => 'Break the payment and watch the three numbers. They must always agree.';

  @override
  String get labOrders => 'orders paid';

  @override
  String get labCharges => 'charges';

  @override
  String get labDifference => 'difference';

  @override
  String get labScenarios => 'Accidents';

  @override
  String get labPlayAll => 'Play all 11';

  @override
  String labPlaying(int i, int n) {
    return '$i of $n';
  }

  @override
  String get labPlay => 'Play';

  @override
  String get labPassed => 'Passed';

  @override
  String get labFailed => 'Not passed';

  @override
  String get labRunning => 'Running';

  @override
  String get labFeed => 'What the server sees';

  @override
  String get labFeedEmpty => 'Every step of a payment appears here: requests, answers of the bank, webhooks.';

  @override
  String get labFaults => 'Break your own next payment';

  @override
  String get faultDrop => 'Lose the answer to \"Pay\"';

  @override
  String get faultDelay => 'Delay the webhook by 8 s';

  @override
  String get faultRepeat => 'Send the webhook 5 times';

  @override
  String get faultLose => 'Lose the webhook';

  @override
  String get faultArmed => 'Armed. Now pay for something.';

  @override
  String labBooks(String shop, String ledger, String bank) {
    return 'Shop $shop · ledger $ledger · bank $bank';
  }

  @override
  String get scLostAnswer => 'The answer got lost';

  @override
  String get scLostAnswerD => 'The server took the request, but the phone never heard back and asks again.';

  @override
  String get scThreeDs => 'The bank\'s window was closed';

  @override
  String get scThreeDsD => 'The customer closes 3-D Secure and pays on the second try.';

  @override
  String get scDeclined => 'Card refused, then paid';

  @override
  String get scDeclinedD => 'The bouquet survives the refusal, another card pays for it.';

  @override
  String get scKilled => 'The app was killed while paying';

  @override
  String get scKilledD => 'The webhook is lost as well. The app finds the result on its next start.';

  @override
  String get scLate => 'The webhook is late';

  @override
  String get scLateD => 'The server asks the bank itself, the late message changes nothing.';

  @override
  String get scStorm => 'A storm of webhooks';

  @override
  String get scStormD => 'Each one comes five times, then all again in reverse order.';

  @override
  String get scPrice => 'A changed price in the request';

  @override
  String get scPriceD => 'Nine peonies for 1 euro: the server refuses.';

  @override
  String get scSeat => 'Two people, one seat';

  @override
  String get scSeatD => 'Twenty clicks at the same moment, exactly one gets the seat.';

  @override
  String get scRenewal => 'The renewal failed';

  @override
  String get scRenewalD => 'A week passes, the card fails, a new card repairs the subscription.';

  @override
  String get scExpired => 'Paid after the code expired';

  @override
  String get scExpiredD => 'The money comes too late and goes back on its own.';

  @override
  String get scPartial => 'Part of the order returned';

  @override
  String get scPartialD => 'Two quick taps on \"Return\" give the money back once.';

  @override
  String get srcApp => 'app';

  @override
  String get srcServer => 'server';

  @override
  String get srcProvider => 'payment company';

  @override
  String get srcWebhook => 'webhook';

  @override
  String get srcLab => 'lab';

  @override
  String evOrderCreated(String price) {
    return 'Order created for $price';
  }

  @override
  String evPaymentStarted(String method) {
    return 'Payment started: $method';
  }

  @override
  String get evRequestRepeated => 'The same request again, the same payment returned';

  @override
  String get evPaymentOpened => 'Payment opened at the payment company';

  @override
  String get evPaymentRefused => 'The payment company refused';

  @override
  String evWebhookReceived(String event) {
    return 'Message received: $event';
  }

  @override
  String evWebhookRepeated(int n) {
    return 'The same message, copy $n. Skipped';
  }

  @override
  String evWebhookDelayed(int s) {
    return 'The message is held back for $s s';
  }

  @override
  String get evWebhookLost => 'The message got lost';

  @override
  String get evWebhookProcessed => 'Message processed';

  @override
  String get evNothingNew => 'Message processed, nothing new in it';

  @override
  String get evProviderAsked => 'The server asked the bank itself';

  @override
  String get evAnswerLost => 'The answer never reached the phone';

  @override
  String get evAppKilled => 'The app was killed';

  @override
  String get evPaymentClosed => 'The attempt is closed';

  @override
  String evRefundAsked(String price) {
    return 'Refund requested: $price';
  }

  @override
  String evRefundDone(String price) {
    return 'Returned: $price';
  }

  @override
  String get evSurplusReturned => 'Extra payment returned on its own';

  @override
  String get evDepositReleased => 'Deposit released';

  @override
  String get evDepositTaken => 'Deposit charged';

  @override
  String evPlanChanged(String from, String to) {
    return 'Subscription: $from → $to';
  }

  @override
  String evPlanRenewed(String price) {
    return 'Renewal charged: $price';
  }

  @override
  String evPlanFailed(String price) {
    return 'Renewal failed: $price';
  }

  @override
  String get evClockMoved => 'The clock was moved a week ahead';

  @override
  String get evPlanSkip => 'The customer skipped a delivery';

  @override
  String get evPlanPause => 'The customer paused the subscription';

  @override
  String get evPlanResume => 'The customer resumed the subscription';

  @override
  String get evPlanCancel => 'The customer canceled the subscription';

  @override
  String get stCreated => 'open';

  @override
  String get stAction => 'waits for the customer';

  @override
  String get stProcessing => 'in progress';

  @override
  String get stAuthorized => 'held';

  @override
  String get stPaid => 'paid';

  @override
  String get stPartRefunded => 'partly returned';

  @override
  String get stRefunded => 'returned';

  @override
  String get stFailed => 'refused';

  @override
  String get stCanceled => 'closed';

  @override
  String get stExpired => 'expired';

  @override
  String get aboutDemo => 'Demo. No real money: Stripe in test mode, SBP and VietQR on simulators.';
}
