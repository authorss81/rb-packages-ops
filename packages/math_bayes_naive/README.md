# math_bayes_naive

Multinomial and Gaussian Naive Bayes classifiers written in pure Redblue.

## Features

- `train_multinomial(docs, labels, alpha)` for discrete token/bag-of-words classification with Laplace smoothing
- `train_gaussian(features, labels, var_smoothing)` for continuous feature vectors using per-class mean & variance
- Numerically stable `log_sum_exp` probability normalization (underflow guard)
- `predict`, `predict_proba`, `predict_batch`, `accuracy`
- `confusion_matrix(y_true, y_pred)` with per-class precision, recall, F1, and macro-F1
