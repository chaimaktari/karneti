-- Minimal versioned lexicon seed (P02). Expanded in P09. Fictitious-free reference data only.
INSERT INTO lexicon_entries (id, trade, canonical, aliases, units, version) VALUES
 ('tomato', 'GROCERY', '{"fr":"Tomates","ar":"طماطم"}', ARRAY['طماطم','طماطيم','tmatem','tomate','tomates'], ARRAY['kg','g'], 1),
 ('bread',  'GROCERY', '{"fr":"Pain","ar":"خبز"}',      ARRAY['خبز','خبزة','khobz','khobza','pain','baguette'], ARRAY['piece'], 1),
 ('milk',   'GROCERY', '{"fr":"Lait","ar":"حليب"}',     ARRAY['حليب','7lib','hlib','lait'], ARRAY['l','piece'], 1);
