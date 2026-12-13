// @ts-check
import { z } from "zod";
import { ALLOWED_IMAGE_MIME_TYPES } from "./config.js";

export const uploadedFileSchema = z.object({
  fieldname: z
    .string()
    .refine((name) => name === "image" || name === "file", {
      message: "Unexpected upload field name.",
    }),
  path: z.string().min(1),
  size: z.number().int().positive(),
  mimetype: z
    .string()
    .refine((mime) => ALLOWED_IMAGE_MIME_TYPES.has(mime.toLowerCase()), {
      message: "Unsupported image MIME type.",
    }),
});

export const analyzeMealQuerySchema = z
  .object({
    confidence_threshold: z.coerce.number().min(0).max(1).optional(),
  })
  .strict();

export const mealItemSchema = z
  .object({
    name: z.string().min(1),
    category: z.string().optional(),
    estimated_weight_g: z.number().nonnegative().optional(),
    calories_kcal: z.number().nonnegative().optional(),
    protein_g: z.number().nonnegative().optional(),
    carbs_g: z.number().nonnegative().optional(),
    fat_g: z.number().nonnegative().optional(),
    fiber_g: z.number().nonnegative().optional(),
    confidence: z.union([z.string(), z.number()]).optional(),
    notes: z.string().nullable().optional(),
  })
  .passthrough();

export const mealTotalsSchema = z
  .object({
    total_weight_g: z.number().nonnegative().optional(),
    total_calories_kcal: z.number().nonnegative().optional(),
    total_protein_g: z.number().nonnegative().optional(),
    total_carbs_g: z.number().nonnegative().optional(),
    total_fat_g: z.number().nonnegative().optional(),
    total_fiber_g: z.number().nonnegative().optional(),
  })
  .passthrough();

export const upstreamMealOutputSchema = z
  .object({
    is_food: z.boolean().optional(),
    json_parse_error: z.boolean().optional(),
    scale_reference: z.string().optional(),
    reference_object: z.string().nullable().optional(),
    items: z.array(mealItemSchema).optional(),
    meal_totals: mealTotalsSchema.optional(),
    disclaimer: z.string().optional(),
  })
  .passthrough();

const TEXT_PAYLOAD_PREFIXES = ["<!doctype", "<html", "<script", "<?php", "<svg"];

/**
 * Checks if buffer begins with recognized image magic bytes (JPEG, PNG, WebP, HEIC/HEIF).
 * @param {Buffer} buffer
 * @returns {boolean}
 */
export function hasValidImageMagicBytes(buffer) {
  if (buffer.length < 4) return false;
  // JPEG: FF D8 FF
  if (buffer[0] === 0xff && buffer[1] === 0xd8 && buffer[2] === 0xff) {
    return true;
  }
  // PNG: 89 50 4E 47
  if (
    buffer[0] === 0x89 &&
    buffer[1] === 0x50 &&
    buffer[2] === 0x4e &&
    buffer[3] === 0x47
  ) {
    return true;
  }
  // WebP: RIFF....WEBP
  if (
    buffer.length >= 12 &&
    buffer.subarray(0, 4).toString("ascii") === "RIFF" &&
    buffer.subarray(8, 12).toString("ascii") === "WEBP"
  ) {
    return true;
  }
  // HEIC / HEIF ISO BMFF: ....ftyp
  if (buffer.length >= 12 && buffer.subarray(4, 8).toString("ascii") === "ftyp") {
    return true;
  }
  return false;
}

/**
 * Rejects script/HTML smuggling and requires valid image signatures for generic octet-stream uploads.
 * @param {Buffer} buffer
 * @param {string} mimetype
 * @returns {{ valid: boolean; reason?: string }}
 */
export function validateImageBufferContent(buffer, mimetype) {
  const head = buffer.subarray(0, 64).toString("utf8").trimStart().toLowerCase();
  if (TEXT_PAYLOAD_PREFIXES.some((prefix) => head.startsWith(prefix))) {
    return { valid: false, reason: "Uploaded content appears to be markup/script rather than an image." };
  }
  if (mimetype.toLowerCase() === "application/octet-stream" && !hasValidImageMagicBytes(buffer)) {
    return { valid: false, reason: "Unrecognized image file signature for octet-stream upload." };
  }
  return { valid: true };
}
