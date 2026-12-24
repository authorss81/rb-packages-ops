# ai_confusion_matrix

Pure Redblue classification metrics. The package builds a labeled confusion
matrix and derives accuracy, precision, recall, and F1 scores, including macro,
micro, and support-weighted averages. It has no FFI, C shim, or host
dependency.

Labels are sorted deterministically when omitted. Pass an explicit label list
to preserve a required order exactly. Zero denominators produce `0` instead of
NaN, every score is bounded to `[0, 1]`, and invalid input returns a structured
error record.

Concept id: `ai_ai_confusion_matrix`

## Install and import

```redblue
import ai_confusion_matrix to C
```

## API

### `confusion_matrix(y_true, y_pred, labels)`

Returns a record with `ok`, `labels`, `matrix` (true labels are rows, predicted
labels are columns), `counts`, `confusion_matrix`, `size`, `total`, `support`,
and `predicted` fields. `labels` may be a list or an options record such as
`{labels: ["dog", "cat"]}`.

```redblue
set cm to C.confusion_matrix(["cat", "dog", "cat"], ["cat", "dog", "cat"])
expect cm.labels to be ["cat", "dog"]
expect cm.matrix to be [[2, 0], [0, 1]]
```

`confusion_matrix_counts` returns just the matrix and
`confusion_matrix_labels` returns just the ordered label list.

### `accuracy_score(y_true, y_pred, labels)`

Returns the fraction of samples whose true and predicted labels match. An empty
input scores `0`. A confusion-matrix record may be passed as the first argument.

```redblue
expect C.accuracy_score(["a", "b"], ["a", "b"]) to be 1
```

### `precision_recall_f1(y_true, y_pred, labels)`

Returns per-class `precision`, `recall`, and `f1` lists plus `support`,
`predicted`, and a `per_class` list of records. Precision is `0` when a class
has no predicted positives; recall is `0` when a class has no actual positives;
F1 is `0` when precision plus recall is `0`. A confusion-matrix record may be
passed as the first argument.

```redblue
set prf to C.precision_recall_f1(["a", "a"], ["b", "b"], ["a", "b"])
expect prf.precision to be [0, 0]
expect prf.recall to be [0, 0]
expect prf.f1 to be [0, 0]
```

### `macro_average(...)`, `micro_average(...)`, `weighted_average(...)`

Each accepts `(y_true, y_pred, labels)` or a metrics record from
`precision_recall_f1`. The result record contains `precision`, `recall`, `f1`,
the matching `macro_*`, `micro_*`, or `weighted_*` aliases, plus `accuracy`,
`labels`, `matrix`, and `support`.

Macro averaging treats every label equally. Micro averaging counts every
sample and therefore equals accuracy for single-label classification. Weighted
averaging weights each label by its support and returns `0` for empty input.

```redblue
set macro to C.macro_average(["cat", "dog"], ["cat", "dog"])
expect macro.f1 to be 1
```

## Errors

Mismatched lengths, unknown labels, duplicate explicit labels, non-list inputs,
and non-scalar labels return records with `ok: no`, `valid: no`, a stable
`kind`/`error_code`/`code`, and a human-readable `detail`. Mismatched lengths
also include `expected` and `actual`; unknown labels include the offending
`label` and `index`.

```redblue
set error to C.confusion_matrix(["a"], ["a", "b"])
expect error.ok to be no
expect error.kind to be "length_mismatch"
```
