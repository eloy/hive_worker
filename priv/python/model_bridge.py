from erlport.erlang import set_message_handler, cast
from erlport.erlterms import Atom
import sys

message_handler = None
model = None

def init_model(model_path):
  global model

  model_path = model_path.decode("utf-8")

  sys.path.insert(1, model_path)
  from model import model_factory

  model = model_factory()
  return Atom(b'ok')


def infer(data):
  prediction, score = model.infer(data.decode("utf-8"))
  return (Atom(b'ok'), prediction, score)
