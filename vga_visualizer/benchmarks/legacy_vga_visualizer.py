#!/usr/bin/env python3
# Frozen copy of the original renderer (commit d0b26b8), kept only as the
# "before" baseline for benchmarks/benchmark.py. Do not use it for real work.
import re
from PIL import Image
import numpy as np
import os


def parse_vga_file(filename):
    """Parse the VGA output file, handling any number of frames."""
    frames = {}

    print("  Reading file...")
    with open(filename, "r") as f:
        for line in f:
            match = re.search(
                r"Frame (\d+) Line (\d+) Pixel (\d+): R=(\d+) G=(\d+) B=(\d+)", line
            )
            if match:
                frame_num = int(match.group(1))
                line_num = int(match.group(2))
                pixel_num = int(match.group(3))
                r = int(match.group(4)) * 17
                g = int(match.group(5)) * 17
                b = int(match.group(6)) * 17

                # Clamp coordinates to screen bounds
                line_num = min(line_num, 479)
                pixel_num = min(pixel_num, 639)

                # Initialize frame array if not exists
                if frame_num not in frames:
                    frames[frame_num] = np.zeros((480, 640, 3), dtype=np.uint8)

                frames[frame_num][line_num, pixel_num] = [r, g, b]

    return frames


def fill_missing_pixels(img_array):
    """Fill missing pixels using nearest neighbor (horizontal propagation)."""
    height, width = img_array.shape[:2]

    for y in range(height):
        last_color = None

        # Forward pass: fill gaps with last known color
        for x in range(width):
            if np.any(img_array[y, x] > 0):  # Has color
                last_color = img_array[y, x].copy()
            elif last_color is not None:  # Fill gap
                img_array[y, x] = last_color

        # Backward pass: fill any remaining gaps at start of line
        last_color = None
        for x in range(width - 1, -1, -1):
            if np.any(img_array[y, x] > 0):
                last_color = img_array[y, x].copy()
            elif last_color is not None:
                img_array[y, x] = last_color

    return img_array


def main():
    input_filename = "vga_output.txt"

    if not os.path.exists(input_filename):
        print(f"ERROR: {input_filename} not found!")
        return

    print(f"Parsing {input_filename}...")
    frames = parse_vga_file(input_filename)

    if not frames:
        print("ERROR: No frame data found in file!")
        return

    print(f"Found {len(frames)} frames to render.")

    # Optional: Create output directory if it doesn't exist
    output_dir = "rendered_frames"
    if not os.path.exists(output_dir):
        os.makedirs(output_dir)
        print(f"Created directory: {output_dir}")

    for frame_num in sorted(frames.keys()):
        img_array = frames[frame_num]

        # Count sampled pixels (for debugging stats)
        sampled = np.count_nonzero(np.any(img_array > 0, axis=2))

        # Fill missing pixels to reconstruct full image
        img_array = fill_missing_pixels(img_array)

        # Save the image
        img = Image.fromarray(img_array, "RGB")

        # Determine filename
        filename = f"frame_{frame_num:05d}.png"  # Padded with zeros for sorting
        save_path = os.path.join(output_dir, filename)

        img.save(save_path)

        print(f"  Saved Frame {frame_num} ({sampled} sampled pixels) -> {filename}")

    print("\nDone!")


if __name__ == "__main__":
    main()
