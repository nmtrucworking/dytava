# Biên dịch bằng XeLaTeX (hỗ trợ Unicode tiếng Việt + phông Times New Roman)
$pdf_mode = 5;          # 5 = xelatex
$xelatex = 'xelatex -synctex=1 -interaction=nonstopmode -file-line-error %O %S';
$out_dir = 'build';
@default_files = ('main.tex');
