/// Guides, official links and helplines for the More pages. Trains and Buses each have their own
/// (nothing shared). Content checked 7 Dec 2026; each guide links its official source.
library;

const guideChecked = '7 Dec 2026';

sealed class GB {
  const GB();
}

class GP extends GB {
  final String t;
  const GP(this.t);
}

class GH extends GB {
  final String t;
  const GH(this.t);
}

class GKT extends GB {
  final List<(String, String)> rows;
  const GKT(this.rows);
}

class GUL extends GB {
  final List<String> items;
  const GUL(this.items);
}

class Guide {
  final String id, title, sub, url, urlLabel;
  final List<GB> body;
  const Guide(this.id, this.title, this.sub, this.url, this.urlLabel, this.body);
}

class Link {
  final String title, host, url;
  final String icon; // train, ticket, cart, link, bus
  const Link(this.title, this.host, this.url, this.icon);
}

class Helpline {
  final String number, desc, dial;
  const Helpline(this.number, this.desc, this.dial);
}

// ======================================================================= trains

const trainGuides = <Guide>[
  Guide('classes', 'Travel classes', '1A, 2A, 3A, SL, CC… what each code means', 'https://www.indianrail.gov.in/', 'indianrail.gov.in', [
    GP('Every reserved ticket shows a class code. The letter at the start of a coach number tells you its class.'),
    GKT([
      ('1A', 'AC First Class · lockable cabins, the most comfortable · coach H'),
      ('2A', 'AC 2-tier · two berths high, with curtains · coach A'),
      ('3A', 'AC 3-tier · three berths high · coach B'),
      ('3E', 'AC 3-tier Economy · a tighter, cheaper 3A · coach M'),
      ('SL', 'Sleeper · non-AC, three berths high · coach S'),
      ('CC', 'AC Chair Car · reclining seats on day trains · coach C'),
      ('EC', 'Executive Chair Car · wider seats (Shatabdi, Vande Bharat) · coach E'),
      ('2S', 'Second Sitting · non-AC reserved seats · coach D'),
      ('GN / UR', 'General · unreserved; buy on UTS or at the counter'),
    ]),
    GH('Berth codes'),
    GKT([('LB', 'Lower berth'), ('MB', 'Middle berth'), ('UB', 'Upper berth'), ('SL', 'Side lower'), ('SU', 'Side upper')]),
  ]),
  Guide('quotas', 'Booking quotas', 'General, Tatkal, Ladies, Senior citizen…', 'https://www.indianrail.gov.in/', 'indianrail.gov.in', [
    GP('Seats on each train are split into quotas. The quota you book in decides which waiting list you join.'),
    GKT([
      ('GN', 'General · the normal quota most people book'),
      ('TQ', 'Tatkal · last-minute booking, opens the day before'),
      ('PT', 'Premium Tatkal · Tatkal with fares that rise with demand'),
      ('LD', 'Ladies · women travelling alone or with a young child'),
      ('SS', 'Lower berth · for senior citizens and pregnant women'),
      ('HP', 'Divyangjan · passengers with disabilities (railway concession card)'),
      ('DF / HO', 'Defence and official quotas'),
      ('FT', 'Foreign Tourist · foreign passport holders'),
      ('RL / PQ', 'Remote location and pooled quotas · seats kept for stations along the route'),
    ]),
    GP('Most people just pick General or Tatkal. The other quotas have rules you must meet, and you may be asked for proof on board.'),
  ]),
  Guide('tatkal', 'Tatkal booking tips', 'When it opens and how to be ready', 'https://www.irctc.co.in/', 'irctc.co.in', [
    GKT([('Opens', "One day before the journey (the journey day isn't counted)"), ('AC classes', '10:00 am'), ('Non-AC', '11:00 am (Sleeper, 2S…)')]),
    GH('Before booking day'),
    GUL([
      'Online Tatkal needs an Aadhaar-authenticated IRCTC account (since 1 July 2025). You also confirm with an Aadhaar OTP while booking (since 15 July 2025).',
      "Save passengers in your IRCTC master list so you don't type names at 10 am.",
      'Keep UPI or a card ready; payment is where most bookings time out.',
    ]),
    GH('On the day'),
    GUL(['Log in a few minutes early with the train, date and class ready.', "Booking agents can't book Tatkal in the first 30 minutes.", 'Confirmed Tatkal tickets usually get no refund if you cancel.']),
    GH('Normal booking'),
    GP('Regular tickets open 60 days ahead (journey day not counted) at 8 am. On that opening day, only Aadhaar-authenticated accounts can book online.'),
  ]),
  Guide('waitlist', 'Waitlist & ticket status', 'CNF, RAC, WL, GNWL, RLWL…', 'https://www.indianrail.gov.in/enquiry/PNR/PnrEnquiry.html', 'PNR enquiry', [
    GKT([
      ('CNF', 'Confirmed · you have a coach and berth'),
      ('RAC', 'Reservation Against Cancellation · you can travel, sharing a side-lower berth until one frees up'),
      ('WL', 'Waitlisted · no seat yet; moves up as others cancel'),
      ('GNWL', 'General waitlist · trips from the start of the route or near it; clears most often'),
      ('RLWL', 'Remote location waitlist · trips from big stations along the route'),
      ('PQWL', 'Pooled quota waitlist · short trips; clears less often'),
      ('RSWL', 'Roadside station waitlist'),
      ('TQWL', 'Tatkal waitlist'),
    ]),
    GH('Good to know'),
    GUL([
      'Your PNR shows two statuses: when you booked (say WL 12) and now (say WL 4).',
      'Trains leaving between 5 am and 2 pm get their first chart the evening before; others about 8 hours before departure. Your status is settled then.',
      "An e-ticket that is still fully waitlisted after the chart is cancelled and refunded automatically. You can't travel in a reserved coach on it.",
    ]),
  ]),
  Guide('cancel', 'Cancellation basics', 'What happens when you cancel', 'https://www.irctc.co.in/', 'irctc.co.in', [
    GP('New refund slabs for confirmed tickets came in between 1 and 15 April 2026. IRCTC shows the exact amount before you confirm a cancellation.'),
    GKT([('72 h+ before', 'Flat cancellation charge per passenger'), ('72–24 h', '25% of the fare deducted (minimum charge applies)'), ('24–8 h', '50% deducted (minimum charge applies)'), ('Under 8 h', 'No refund')]),
    GH('Other cases'),
    GUL([
      'Confirmed Tatkal tickets: usually no refund.',
      'E-tickets still fully waitlisted after the chart are cancelled and refunded automatically.',
      "If the train is cancelled, or runs very late and you don't travel, you can claim a refund (for e-tickets, file a TDR on IRCTC).",
      'You can change your boarding station up to 30 minutes before the train leaves.',
    ]),
  ]),
  Guide('luggage', 'Luggage & travel tips', 'Carry-on, documents, safety', 'https://indianrail.gov.in/luggage_Rule.html', 'Rules for luggage', [
    GP('Free allowance per passenger, and the most you can carry by paying extra:'),
    GKT([('1A', '70 kg free · up to 150 kg'), ('2A / FC', '50 kg free · up to 100 kg'), ('SL', '40 kg free · up to 80 kg'), ('3A / 3E / CC', '40 kg · no extra allowed'), ('2S', '35 kg free · up to 70 kg')]),
    GUL([
      'Booked extra luggage, up to the limit, costs 1.5× the luggage rate. Unbooked extra found in the coach is charged 6× (minimum ₹50).',
      'You can book extra luggage online with your ticket (not in 3A, 3E or CC).',
      'Bag size inside the coach: 55 × 45 × 22.5 cm in 3A, 3E and CC; 100 × 60 × 25 cm in other classes.',
    ]),
    GH('Travel tips'),
    GUL(['Carry an original photo ID along with your ticket.', 'Chain and lock bags under the lower berth at night.', 'For help on the train call 139; for security, 182 (RPF); in an emergency, 112.']),
  ]),
];

const trainLinks = <Link>[
  Link('Live train status — NTES', 'enquiry.indianrail.gov.in', 'https://enquiry.indianrail.gov.in/mntes/', 'train'),
  Link('PNR enquiry — Indian Railways', 'www.indianrail.gov.in', 'https://www.indianrail.gov.in/enquiry/PNR/PnrEnquiry.html', 'ticket'),
  Link('Book tickets — IRCTC', 'www.irctc.co.in', 'https://www.irctc.co.in/nget/train-search', 'cart'),
  Link('Unreserved tickets — UTS', 'www.utsonmobile.indianrail.gov.in', 'https://www.utsonmobile.indianrail.gov.in/', 'ticket'),
  Link('Food on train — IRCTC e-Catering', 'www.ecatering.irctc.co.in', 'https://www.ecatering.irctc.co.in/', 'link'),
  Link('Tour packages — IRCTC Tourism', 'www.irctctourism.com', 'https://www.irctctourism.com/', 'link'),
  Link('Complaints — Rail Madad', 'railmadad.indianrailways.gov.in', 'https://railmadad.indianrailways.gov.in/', 'link'),
];

const trainHelplines = <Helpline>[
  Helpline('139', 'Rail enquiry & help', '139'),
  Helpline('182', 'RPF · security on trains', '182'),
  Helpline('112', 'National emergency', '112'),
];

// ======================================================================= buses

const busGuides = <Guide>[
  Guide('btypes', 'Bus types', 'Palle Velugu, Express, Super Luxury, Rajadhani, Garuda Plus…', 'https://tgsrtc.telangana.gov.in/reservation-coach-types', 'TGSRTC coach types', [
    GP('Roughly from cheapest to most comfortable:'),
    GKT([
      ('Palle Velugu', 'Ordinary buses to villages and towns; Mini Palle Velugu on small roads'),
      ('Express', 'Non-AC, fewer stops between towns'),
      ('Deluxe', 'Non-AC with better seats (Semi Deluxe is a step below)'),
      ('Super Luxury', 'Non-AC, reclining semi-sleeper seats'),
      ('Lahari', 'Sleeper and sleeper-cum-seater buses: AC, and non-AC Lahari Hybrid'),
      ('Rajadhani', '12 m AC buses, fare between Super Luxury and Garuda Plus'),
      ('Garuda Plus', 'Multi-axle AC (Volvo, Scania, Mercedes-Benz) on long intercity and interstate routes'),
    ]),
    GH('City buses'),
    GKT([('City Ordinary', 'Basic city service'), ('Metro Express', 'Fewer stops'), ('Metro Deluxe', 'More comfortable seats'), ('Green Metro Luxury', 'AC city buses'), ('Pushpak', 'AC buses to the airport')]),
    GP('Types starting with E- in this app (E-Express, E-Garuda…) are electric versions.'),
  ]),
  Guide('mahalakshmi', 'Mahalakshmi free travel', 'Who rides free, and in which buses', 'https://tgsrtc.telangana.gov.in/', 'tgsrtc.telangana.gov.in', [
    GP('Women, girls and transgender persons living in Telangana travel free on TGSRTC buses inside the state. The conductor gives you a zero-fare ticket.'),
    GKT([
      ('Free in', 'Palle Velugu, Express, City Ordinary and Metro Express'),
      ('Normal fare', 'Other services (Deluxe, Super Luxury, AC buses)'),
      ('Where', 'Anywhere inside Telangana; on interstate Express and Palle Velugu buses, free up to the state border'),
    ]),
    GH('Good to know'),
    GUL(['Carry an ID that shows a Telangana address; the conductor may ask for it.', 'The scheme started on 9 December 2023.']),
  ]),
  Guide('passes', 'Bus passes', 'Student, city commuter and airport passes', 'https://online.tsrtcpass.in/', 'TGSRTC bus pass portal', [
    GH('Students'),
    GUL([
      'Free pass for students under 12, and for girl students up to Class X (below 18), for the academic year.',
      'Concessional route passes in cities and towns, monthly or quarterly.',
      'District high school and college passes, monthly or quarterly.',
    ]),
    GH('City commuters (Hyderabad)'),
    GKT([('Ordinary', '₹1,400 a month'), ('Metro Express', '₹1,600 a month'), ('Metro Deluxe', '₹1,800 a month')]),
    GP('Rates from 9 June 2025. There are also Green Metro Luxury AC passes and Pushpak airport passes.'),
    GH('Others'),
    GP('Passes for people with disabilities, journalists, dialysis patients, freedom fighters and NGOs.'),
    GH('How to apply'),
    GP('Apply online at online.tsrtcpass.in, then collect the pass at the counter you picked once you get the SMS.'),
  ]),
];

const busLinks = <Link>[
  Link('Book tickets — TGSRTC', 'www.tgsrtcbus.in', 'https://www.tgsrtcbus.in/', 'ticket'),
  Link('Bus passes — TGSRTC', 'online.tsrtcpass.in', 'https://online.tsrtcpass.in/', 'ticket'),
  Link('Bus types — TGSRTC', 'tgsrtc.telangana.gov.in', 'https://tgsrtc.telangana.gov.in/reservation-coach-types', 'bus'),
  Link('TGSRTC official site', 'tgsrtc.telangana.gov.in', 'https://tgsrtc.telangana.gov.in/', 'link'),
];

const busHelplines = <Helpline>[
  Helpline('040 6944 0000', 'TGSRTC enquiry', '04069440000'),
  Helpline('040 2345 0033', 'TGSRTC enquiry', '04023450033'),
  Helpline('80082 04216', 'Hyderabad city bus pass · 8 am–8 pm, working days', '8008204216'),
  Helpline('112', 'National emergency', '112'),
];
const busEmail = 'online.support@tgsrtcbus.in';

// ======================================================================= notices

String trainNotice(String dataDate) =>
    "misfitx's transit is an independent app. It is not affiliated with Indian Railways, IRCTC, CRIS/NTES or any government body. "
    'Train timings come from a community-made timetable (data from ${prettyMonth(dataDate)}) and may have changed. '
    'Live running status comes from NTES. Please check official sources before you travel.';

const busNotice = "misfitx's transit is an independent app. It is not affiliated with TGSRTC or any government body. "
    'Bus timings and live positions come from TGSRTC open data (via reclaim.city) and can be late or missing. '
    'Please check with TGSRTC before you travel.';

String trainCard(String dataDate) =>
    'Not an official app. Not affiliated with Indian Railways, IRCTC or CRIS. Timetable from community-made data (${prettyMonth(dataDate)}); check NTES for current timings.';
const busCard = 'Not an official app. Not affiliated with TGSRTC. Bus data from TGSRTC open data via reclaim.city; check TGSRTC for current timings.';

/// '2025-11-09' -> 'Nov 2025'
String prettyMonth(String iso) {
  final m = RegExp(r'^(\d{4})-(\d{2})').firstMatch(iso);
  if (m == null) return iso.isEmpty ? 'an unknown date' : iso;
  const n = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${n[int.parse(m.group(2)!) - 1]} ${m.group(1)}';
}
