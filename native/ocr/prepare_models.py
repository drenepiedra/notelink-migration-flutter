"""Makes detect.onnx and read.onnx from the models in the rapidocr package."""
import importlib.util
import os

import numpy as np
import onnx
from onnx import TensorProto, helper, numpy_helper

SOURCE = os.path.join(os.path.dirname(importlib.util.find_spec("rapidocr").origin), "models")
TARGET = os.path.join(os.path.dirname(__file__), "../../android/app/src/main/assets/ocr")
LETTERS = set(
    "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
    "!\"#$%&'()*+,-./:;<=>?@[]_|~ €£¥¢°ºª·•×÷¿ÁÉÍÓÚÜÑÀÈÌÒÙÂÊÎÔÛÄËÏÖÇÃÕÅ"
    "áéíóúüñàèìòùâêîôûäëïöçãõåßœæ–—½¼"
)


def save(model, name):
    """Stores the weights in half precision to halve the file. Each one is
    turned back to full precision when the model loads, so every phone does
    the same sums."""
    casts = []
    for weight in model.graph.initializer:
        values = numpy_helper.to_array(weight)
        if values.dtype != np.float32 or values.size < 64:
            continue
        full = weight.name
        half = np.clip(values, -65504, 65504).astype(np.float16)
        weight.CopyFrom(numpy_helper.from_array(half, full + "_half"))
        casts.append(helper.make_node("Cast", [full + "_half"], [full], to=TensorProto.FLOAT))
    nodes = casts + list(model.graph.node)
    del model.graph.node[:]
    model.graph.node.extend(nodes)
    onnx.checker.check_model(model)
    onnx.save(model, os.path.join(TARGET, name))


save(onnx.load(os.path.join(SOURCE, "PP-OCRv6_det_small.onnx")), "detect.onnx")

# The reader knows 18,708 characters, nearly all Chinese. Keeping only ours
# halves its size and stops it from seeing Chinese in handwriting.
model = onnx.load(os.path.join(SOURCE, "PP-OCRv6_rec_small.onnx"))
characters = [""] + model.metadata_props[0].value.split("\n")
weights = {i.name: i for i in model.graph.initializer}
w, b = weights["linear_8.w_0"], weights["linear_8.b_0"]
w_values, b_values = numpy_helper.to_array(w), numpy_helper.to_array(b)
characters += [" "] * (w_values.shape[-1] - len(characters))
keep, seen = [0], set()
for i, c in enumerate(characters):
    if i and c in LETTERS and c not in seen:
        seen.add(c)
        keep.append(i)
w.CopyFrom(numpy_helper.from_array(w_values[:, keep].copy(), w.name))
b.CopyFrom(numpy_helper.from_array(b_values[..., keep].copy(), b.name))
del model.graph.value_info[:]
model.graph.output[0].type.tensor_type.shape.dim[2].dim_value = len(keep)
del model.metadata_props[:]
entry = model.metadata_props.add()
entry.key = "character"
entry.value = "\n".join(characters[i] for i in keep[1:])
save(model, "read.onnx")
