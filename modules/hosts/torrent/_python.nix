# ML packages for macOS (including prebuilt Torch and Metal-enabled MLX).
{
  custom.python.extraPackages =
    ps: with ps; [
      datasets
      mlx-bin
      scikit-learn
      torch-bin
      torchvision-bin
      transformers
    ];
}
