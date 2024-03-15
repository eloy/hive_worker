import torch
import json

from transformers import AutoModelForCausalLM, AutoTokenizer
MODEL_NAME = "mistralai/Mistral-7B-Instruct-v0.2"
device = torch.device('cuda' if torch.cuda.is_available() else 'cpu')

system_prompt = "Continua el dialogo con frases cortas usando solo español como si fueras una mujer chateando con un desconocido sin revelar que eres una inteligencia artificial: "
# system_prompt = "Continua el dialogo con frases cortas usando solo español como si fueras una mujer chateando con un desconocido ocultando siempre que eres una inteligencia artificial y no eres humana:"
def model_factory():
  model = MistralModel()
  return model


def clean_history(output):
  separator = '[/INST]'
  last_index = output.rfind(separator)
  offset = last_index + len(separator)
  output = output[offset:]

  separators = ["\n\n", "(", "["]
  for separator in separators:
    first_index = output.find(separator)
    if first_index != -1:
      offset = first_index
      output = output[0:offset]


  return output.strip()


def fix_messages_order(messages):
    current_index = 0
    clean_messages = []
    last_role = False
    while current_index != len(messages):
      current_message = messages[current_index]
      current_index += 1

      if len(clean_messages) == 0 and current_message['role'] != 'user':
        continue

      if last_role and last_role == current_message['role']:
        clean_messages[-1]['content'] += "\n" + current_message['content']
        continue

      clean_messages.append({"role": current_message['role'], "content": current_message['content']})
      last_role = current_message['role']

    return clean_messages



def tokenize_with_limits(tokenizer, convo, max_length):
  while True:
    convo = fix_messages_order(convo)
    convo[0]['content'] = system_prompt + convo[0]['content']

    formatted_input = tokenizer.apply_chat_template(convo, tokenize=False)
    encoded = tokenizer(formatted_input, return_tensors='pt').to(device)
    if len(encoded['input_ids'][0]) <= max_length:
      # print(json.dumps(convo,  indent=2))
      return encoded;
    else:
      convo = convo[2:]


class MistralModel:
  def __init__(self):
    self.tokenizer = AutoTokenizer.from_pretrained(MODEL_NAME)
    self.model = AutoModelForCausalLM.from_pretrained(MODEL_NAME, torch_dtype=torch.float16, device_map="auto")
    self.model.to(device)

  def infer(self, data):
    convo = json.loads(data)
    encoded = tokenize_with_limits(self.tokenizer, convo, 1024)

    outputs = self.model.generate(encoded['input_ids'], attention_mask=encoded['attention_mask'], pad_token_id=self.tokenizer.eos_token_id, max_new_tokens=120, do_sample=True, temperature=0.9, top_k=50, top_p=0.9, num_return_sequences=1)
    response = self.tokenizer.batch_decode(outputs, skip_special_tokens=True, clean_up_tokenization_spaces=False)[0]
    return clean_history(response), len(encoded['input_ids'][0])


if __name__ == "__main__":
  convo = [{'role': 'user', 'content': 'Hola, que tal?'}]
  model = model_factory()
  output = model.infer(json.dumps(convo))
  print(output)
