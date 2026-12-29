/**
 * Image Compression Service
 * 图片压缩服务 - 使用鸿蒙原生 ImageKit
 */

import { image } from '@kit.ImageKit';
import { fileIo } from '@kit.CoreFileKit';

/**
 * 压缩配置
 */
export interface CompressOptions {
  maxWidth?: number;      // 最大宽度，默认 1920
  maxHeight?: number;     // 最大高度，默认 1920
  quality?: number;       // 压缩质量 1-100，默认 80
}

/**
 * 图片压缩服务类
 */
export class ImageCompressService {
  /**
   * 压缩图片
   * @param sourcePath 源图片路径（支持 file:// 前缀）
   * @param destPath 目标图片路径
   * @param options 压缩配置
   * @returns 压缩后的文件路径
   */
  static async compressImage(
    sourcePath: string,
    destPath: string,
    options?: CompressOptions
  ): Promise<string> {
    const maxWidth = options?.maxWidth || 1920;
    const maxHeight = options?.maxHeight || 1920;
    const quality = options?.quality || 80;

    // 移除 file:// 前缀
    const actualSourcePath = sourcePath.startsWith('file://')
      ? sourcePath.substring(7)
      : sourcePath;

    console.info(`ImageCompressService: Compressing ${actualSourcePath}`);

    // 创建图片源
    const imageSource: image.ImageSource = image.createImageSource(actualSourcePath);
    let packedData: ArrayBuffer;
    try {
      packedData = await ImageCompressService.packImage(imageSource, maxWidth, maxHeight, quality);
    } finally {
      await imageSource.release();
    }

    console.info(`ImageCompressService: Compressed size ${packedData.byteLength} bytes`);

    // 写入目标文件
    const destFile: fileIo.File = await fileIo.open(destPath, fileIo.OpenMode.CREATE | fileIo.OpenMode.WRITE_ONLY);
    try {
      const bytesWritten: number = await fileIo.write(destFile.fd, packedData);
      if (bytesWritten !== packedData.byteLength) {
        throw new Error('Incomplete image write');
      }
    } finally {
      await fileIo.close(destFile);
    }

    console.info(`ImageCompressService: Saved to ${destPath}`);

    return destPath;
  }

  private static async packImage(
    imageSource: image.ImageSource,
    maxWidth: number,
    maxHeight: number,
    quality: number
  ): Promise<ArrayBuffer> {
    const imageInfo = await imageSource.getImageInfo();

    console.info(`ImageCompressService: Original size ${imageInfo.size.width}x${imageInfo.size.height}`);

    // 计算缩放后的尺寸
    let targetWidth = imageInfo.size.width;
    let targetHeight = imageInfo.size.height;

    if (targetWidth > maxWidth || targetHeight > maxHeight) {
      const widthRatio = maxWidth / targetWidth;
      const heightRatio = maxHeight / targetHeight;
      const ratio = Math.min(widthRatio, heightRatio);

      targetWidth = Math.floor(targetWidth * ratio);
      targetHeight = Math.floor(targetHeight * ratio);
    }

    console.info(`ImageCompressService: Target size ${targetWidth}x${targetHeight}`);

    // 解码图片为 PixelMap
    const decodingOptions: image.DecodingOptions = {
      desiredSize: {
        width: targetWidth,
        height: targetHeight
      }
    };

    const pixelMap: image.PixelMap = await imageSource.createPixelMap(decodingOptions);
    try {
      const imagePacker: image.ImagePacker = image.createImagePacker();
      try {
        const packingOptions: image.PackingOption = {
          format: 'image/jpeg',
          quality: quality
        };
        return await imagePacker.packing(pixelMap, packingOptions);
      } finally {
        await imagePacker.release();
      }
    } finally {
      await pixelMap.release();
    }
  }

  /**
   * 获取压缩后的文件名
   * @param originalPath 原始文件路径
   * @returns 压缩后的文件名
   */
  static getCompressedFileName(originalPath: string): string {
    const timestamp = Date.now();
    return `compressed_${timestamp}.jpg`;
  }
}
