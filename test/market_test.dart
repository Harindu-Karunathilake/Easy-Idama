import 'package:easy_idama/core/buyer_tools.dart';
import 'package:easy_idama/core/csv.dart';
import 'package:easy_idama/models/chat.dart';
import 'package:easy_idama/models/listing.dart';
import 'package:easy_idama/models/listing_filter.dart';
import 'package:easy_idama/models/market.dart';
import 'package:flutter_test/flutter_test.dart';

Listing _listing({
  String id = 'a',
  double price = 5000000,
  ListingPurpose purpose = ListingPurpose.sale,
  PricePeriod period = PricePeriod.total,
  List<Plot> plots = const [],
  List<String> soldPlots = const [],
}) => Listing(
  id: id,
  title: 'Land',
  description: '',
  category: 'Land',
  price: price,
  ownerId: 'o',
  purpose: purpose,
  pricePeriod: period,
  plots: plots,
  soldPlots: soldPlots,
);

ChatMessage _msg(String id, String sender, {MessageType type = MessageType.text, String? offerId, String? action}) =>
    ChatMessage(
      id: id,
      senderId: sender,
      receiverId: sender == 'a' ? 'b' : 'a',
      text: 'x',
      type: type,
      offerAmount: type == MessageType.offer ? 100 : null,
      offerId: offerId,
      offerAction: action,
    );

void main() {
  group('transfer costs', () {
    test('stamp duty is 3% of the first 100,000 and 4% of the rest', () {
      final c = transferCosts(10000000);
      expect(c.stampDuty, 3000 + 9900000 * 0.04);
      expect(c.notaryFee, 100000);
      expect(transferCosts(50000).stampDuty, 1500);
      expect(transferCosts(0).total, 0);
      expect(transferCosts(1000000, notaryPercent: 2).notaryFee, 20000);
    });
  });

  group('rentals and plots', () {
    test('price label shows the rent period', () {
      expect(
        _listing(price: 85000, purpose: ListingPurpose.rent, period: PricePeriod.month).priceLabel,
        'Rs 85,000 / month',
      );
      expect(_listing().priceLabel, 'Rs 5,000,000');
      expect(
        _listing(price: 0, purpose: ListingPurpose.rent, period: PricePeriod.month).priceLabel,
        'Price on request',
      );
    });

    test('a subdivided block starts from its cheapest available plot', () {
      final l = _listing(
        plots: const [
          Plot(label: 'Lot 1', perches: 10, price: 3000000),
          Plot(label: 'Lot 2', perches: 12, price: 3500000),
          Plot(label: 'Lot 3', perches: 8),
        ],
        soldPlots: const ['Lot 1'],
      );
      expect(l.isSubdivided, isTrue);
      expect(l.availablePlots.map((p) => p.label), ['Lot 2', 'Lot 3']);
      expect(l.fromPrice, 3500000);
      expect(l.priceLabel, 'From Rs 3,500,000');
    });

    test('purpose and plots round-trip through Firestore maps', () {
      final l = Listing.fromMap('x', {
        'name': 'Annex',
        'purpose': 'lease',
        'pricePeriod': 'year',
        'plots': [
          {'label': 'A', 'perches': 10, 'price': 100},
          {'label': ''},
          'junk',
        ],
        'soldPlots': ['A'],
        'photoWarning': true,
      });
      expect(l.purpose, ListingPurpose.lease);
      expect(l.pricePeriod, PricePeriod.year);
      expect(l.plots.single.label, 'A');
      expect(l.soldPlots, ['A']);
      expect(l.photoWarning, isTrue);
      expect(l.toEditableMap()['purpose'], 'lease');
      expect(Listing.fromMap('y', const {'name': 'Old'}).purpose, ListingPurpose.sale);
    });

    test('filter by purpose, also in saved searches', () {
      final items = [_listing(id: 'sale'), _listing(id: 'rent', purpose: ListingPurpose.rent)];
      const f = ListingFilter(purpose: 'rent');
      expect(f.apply(items).map((l) => l.id), ['rent']);
      expect(f.activeCount, 1);
      expect(ListingFilter.fromMap(f.toMap()).purpose, 'rent');
      expect(f.copyWith(purpose: () => null).purpose, isNull);
    });
  });

  group('offers in chat', () {
    test('accept, decline and counter are worked out from later messages', () {
      // Newest first, as the chat stream delivers them.
      final messages = [
        _msg('r2', 'a', type: MessageType.offerReply, offerId: 'o3', action: 'accepted'),
        _msg('o3', 'b', type: MessageType.offer),
        _msg('o2', 'a', type: MessageType.offer),
        _msg('r1', 'b', type: MessageType.offerReply, offerId: 'o1', action: 'declined'),
        _msg('o1', 'a', type: MessageType.offer),
        _msg('t', 'a'),
      ];
      final states = offerStates(messages);
      expect(states['o3'], OfferState.accepted);
      expect(states['o2'], OfferState.countered);
      expect(states['o1'], OfferState.declined);
      expect(states.containsKey('t'), isFalse);
      expect(offerStates([_msg('o', 'a', type: MessageType.offer)])['o'], OfferState.open);
    });

    test('advance payment words trigger the scam warning', () {
      expect(looksLikeAdvancePayment('Please send an ADVANCE of 50,000 first'), isTrue);
      expect(looksLikeAdvancePayment('Pay via eZ Cash to hold it'), isTrue);
      expect(looksLikeAdvancePayment('අත්තිකාරම් එකක් දාන්න'), isTrue);
      expect(looksLikeAdvancePayment('Can we visit on Saturday?'), isFalse);
    });
  });

  group('csv', () {
    test('quotes, commas, semicolons and line breaks', () {
      const text = '﻿title,price,description\r\n"Land, Kandy",100,"He said ""hi""\nline 2"\n\n,,\nHouse,200,x';
      final rows = csvRecords(text);
      expect(rows.length, 2);
      expect(rows[0]['title'], 'Land, Kandy');
      expect(rows[0]['description'], 'He said "hi"\nline 2');
      expect(rows[1]['price'], '200');
      expect(csvRecords('title;price\nA;1').single, {'title': 'A', 'price': '1'});
      expect(csvRecords('only,a,header'), isEmpty);
    });
  });

  group('market trends', () {
    test('change from the first to the last month', () {
      expect(
        LandTrends.change(const [TrendPoint('2026-01', 100, 3), TrendPoint('2026-06', 110, 4)]),
        closeTo(0.1, 1e-9),
      );
      expect(LandTrends.change(const [TrendPoint('2026-01', 100, 3)]), isNull);
    });

    test('wanted headline matches the server wording', () {
      const w = WantedRequest(
        id: 'w',
        userId: 'u',
        userName: 'B',
        category: 'House',
        district: 'Kandy',
        purpose: 'rent',
      );
      expect(w.headline, 'A house to rent in Kandy');
    });
  });
}
