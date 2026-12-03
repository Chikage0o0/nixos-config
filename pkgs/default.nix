# 统一包索引，供 flake packages / overlays 与板级模块复用。
{
  tabby = ./tabby;
  boards = {
    orangepi-zero3 = {
      linux = ./boards/orangepi-zero3/linux;
      uwe5622 = ./boards/orangepi-zero3/uwe5622;
      hciattach-opi = ./boards/orangepi-zero3/hciattach-opi;
    };
  };
}
