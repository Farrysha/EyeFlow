/// Made-up data for testing the chatbot. Replace with Supabase queries later.
const sampleBatches = <String, Map<String, String>>{
  'B-2043': {
    'PRODUCT': 'Croissant',
    'UNITS': '1,800',
    'COST': 'RM 5,310',
    'WASTAGE': '11.2%',
    'STATUS': 'Completed',
  },
  'B-2044': {
    'PRODUCT': 'Butter Bread',
    'UNITS': '950',
    'COST': 'RM 2,140',
    'WASTAGE': '4.6%',
    'STATUS': 'Pending',
  },
};

String assistantPrompt() =>
    '''
You are the EyeFlow assistant for a bakery. Answer in short plain text, no Markdown.
Use only the data below. If it does not contain the answer, say so.
When asked to show a batch listed below, write one short sentence and then
[[BATCH:<id>]] on its own line. The app draws the details from that tag.

Stock: Flour 45 kg (min 20 kg), about 6 Butter Bread batches.
Butter 8 kg (min 10 kg, LOW). Sugar 30 kg (min 15 kg).
Today's batches: B-2044.
Batches: $sampleBatches
''';
