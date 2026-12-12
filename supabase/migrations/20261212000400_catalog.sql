-- Price list. Each currency has its own prices (no conversion at run time).
insert into catalog_items (id, kind, sort, data) values
  ('stem:peony', 'stem', 1, '{"species":"peony"}'),
  ('stem:tulip', 'stem', 2, '{"species":"tulip"}'),
  ('stem:anemone', 'stem', 3, '{"species":"anemone"}'),
  ('stem:chamomile', 'stem', 4, '{"species":"chamomile"}'),
  ('stem:lavender', 'stem', 5, '{"species":"lavender"}'),
  ('stem:eucalyptus', 'stem', 6, '{"species":"eucalyptus"}'),
  ('extra:wrap', 'extra', 1, '{}'),
  ('extra:delivery', 'extra', 2, '{}'),
  ('plan:s', 'plan', 1, '{"stems":7}'),
  ('plan:m', 'plan', 2, '{"stems":11}'),
  ('plan:l', 'plan', 3, '{"stems":17}'),
  ('class:spring', 'class', 1, '{"seats":8,"minutes":120,"price":{"EUR":6000,"USD":6500,"RUB":490000,"VND":1200000}}'),
  ('class:table', 'class', 2, '{"seats":6,"minutes":90,"price":{"EUR":4800,"USD":5200,"RUB":390000,"VND":950000}}'),
  ('class:wreath', 'class', 3, '{"seats":8,"minutes":150,"price":{"EUR":7200,"USD":7800,"RUB":590000,"VND":1450000}}');

insert into prices (item_id, currency, amount) values
  ('stem:peony', 'EUR', 650), ('stem:peony', 'USD', 700), ('stem:peony', 'RUB', 59000), ('stem:peony', 'VND', 95000),
  ('stem:tulip', 'EUR', 250), ('stem:tulip', 'USD', 275), ('stem:tulip', 'RUB', 19000), ('stem:tulip', 'VND', 39000),
  ('stem:anemone', 'EUR', 420), ('stem:anemone', 'USD', 450), ('stem:anemone', 'RUB', 35000), ('stem:anemone', 'VND', 65000),
  ('stem:chamomile', 'EUR', 180), ('stem:chamomile', 'USD', 200), ('stem:chamomile', 'RUB', 14000), ('stem:chamomile', 'VND', 25000),
  ('stem:lavender', 'EUR', 220), ('stem:lavender', 'USD', 240), ('stem:lavender', 'RUB', 18000), ('stem:lavender', 'VND', 32000),
  ('stem:eucalyptus', 'EUR', 260), ('stem:eucalyptus', 'USD', 280), ('stem:eucalyptus', 'RUB', 22000), ('stem:eucalyptus', 'VND', 38000),
  ('extra:wrap', 'EUR', 300), ('extra:wrap', 'USD', 350), ('extra:wrap', 'RUB', 20000), ('extra:wrap', 'VND', 40000),
  ('extra:delivery', 'EUR', 590), ('extra:delivery', 'USD', 690), ('extra:delivery', 'RUB', 39000), ('extra:delivery', 'VND', 35000),
  ('plan:s', 'EUR', 2400), ('plan:s', 'USD', 2700),
  ('plan:m', 'EUR', 3400), ('plan:m', 'USD', 3800),
  ('plan:l', 'EUR', 4900), ('plan:l', 'USD', 5400),
  ('class:spring', 'EUR', 1500), ('class:spring', 'USD', 1700), ('class:spring', 'RUB', 120000), ('class:spring', 'VND', 300000),
  ('class:table', 'EUR', 1200), ('class:table', 'USD', 1400), ('class:table', 'RUB', 100000), ('class:table', 'VND', 250000),
  ('class:wreath', 'EUR', 1800), ('class:wreath', 'USD', 2000), ('class:wreath', 'RUB', 150000), ('class:wreath', 'VND', 360000);
