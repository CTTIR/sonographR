# Contributing

Describe the scientific use case and supply a small synthetic reproducer.
Do not attach identifiable clinical images or private study records. Dataset
contributions need explicit reuse rights, source citations and provenance.

Changes to measurements should document units, coordinate conventions and
missing-data behaviour. Add analytical ground-truth tests where numerical
correctness matters. Keep participant grouping intact in validation examples.
Run the test suite, build all vignettes and run R CMD check before proposing a
release. Real-data checks are explicit opt-in steps in validation/README.md.

Use the existing public functions and architecture where possible. New vendor
volume adapters need a documented geometry source and independently checked
files; unsupported encodings should fail clearly rather than guess geometry.
