import type { RequestHandler } from "express";
import { z, type ZodTypeAny } from "zod";
import { ALLOWED_IMAGE_MIME_TYPES } from "./config.js";

export const emptyQuerySchema = z.object({}).strict();

export const analyzeMealQuerySchema = z
  .object({
    confidence_threshold: z.coerce.number().min(0).max(1).optional(),
  })
  .strict();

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

export const mealItemSchema = z.object({
  name: z.string().min(1).max(200),
  category: z.string().max(100).optional(),
  estimated_weight_g: z.number().nonnegative().optional(),
  estimated_weight_range_g: z.tuple([z.number().nonnegative(), z.number().nonnegative()]).optional(),
  calories_kcal: z.number().nonnegative().optional(),
  protein_g: z.number().nonnegative().optional(),
  carbs_g: z.number().nonnegative().optional(),
  fat_g: z.number().nonnegative().optional(),
  fiber_g: z.number().nonnegative().optional(),
  confidence: z.union([z.string().max(32), z.number().min(0).max(1)]).optional(),
  notes: z.string().max(500).nullable().optional(),
});

export const mealTotalsSchema = z.object({
  total_weight_g: z.number().nonnegative().optional(),
  total_calories_kcal: z.number().nonnegative().optional(),
  total_protein_g: z.number().nonnegative().optional(),
  total_carbs_g: z.number().nonnegative().optional(),
  total_fat_g: z.number().nonnegative().optional(),
  total_fiber_g: z.number().nonnegative().optional(),
});

export const upstreamMealOutputSchema = z.object({
  is_food: z.boolean().optional(),
  json_parse_error: z.boolean().optional(),
  scale_reference: z.string().max(120).optional(),
  reference_object: z.string().max(120).nullable().optional(),
  items: z.array(mealItemSchema).max(50).optional(),
  meal_totals: mealTotalsSchema.optional(),
  disclaimer: z.string().max(500).optional(),
});

export type UpstreamMealOutput = z.infer<typeof upstreamMealOutputSchema>;

/**
 * Validates `req.query`, `req.params`, and `req.body` against Zod schemas.
 */
export function validateRequest(schemas: {
  query?: ZodTypeAny;
  params?: ZodTypeAny;
  body?: ZodTypeAny;
}): RequestHandler {
  return (req, res, next) => {
    const checks: Array<["query" | "params" | "body", ZodTypeAny | undefined]> = [
      ["query", schemas.query],
      ["params", schemas.params],
      ["body", schemas.body],
    ];
    for (const [part, schema] of checks) {
      if (!schema) continue;
      const result = schema.safeParse(req[part]);
      if (!result.success) {
        res.status(400).json({
          success: false,
          error: result.error.issues[0]?.message || `Invalid request ${part}.`,
        });
        return;
      }
    }
    next();
  };
}

const TEXT_PAYLOAD_PREFIXES = ["<!doctype", "<html", "<script", "<?php", "<svg"];

export function hasValidImageMagicBytes(buffer: Buffer): boolean {
  if (buffer.length < 4) return false;
  if (buffer[0] === 0xff && buffer[1] === 0xd8 && buffer[2] === 0xff) {
    return true;
  }
  if (
    buffer[0] === 0x89 &&
    buffer[1] === 0x50 &&
    buffer[2] === 0x4e &&
    buffer[3] === 0x47
  ) {
    return true;
  }
  if (
    buffer.length >= 12 &&
    buffer.subarray(0, 4).toString("ascii") === "RIFF" &&
    buffer.subarray(8, 12).toString("ascii") === "WEBP"
  ) {
    return true;
  }
  if (
    buffer.length >= 12 &&
    buffer.subarray(4, 8).toString("ascii") === "ftyp"
  ) {
    return true;
  }
  return false;
}

export function validateImageBufferContent(
  buffer: Buffer,
  mimetype: string
): { valid: boolean; reason?: string } {
  const head = buffer.subarray(0, 64).toString("utf8").trimStart().toLowerCase();
  if (TEXT_PAYLOAD_PREFIXES.some((prefix) => head.startsWith(prefix))) {
    return {
      valid: false,
      reason: "Uploaded content appears to be markup/script rather than an image.",
    };
  }
  if (
    mimetype.toLowerCase() === "application/octet-stream" &&
    !hasValidImageMagicBytes(buffer)
  ) {
    return {
      valid: false,
      reason: "Unrecognized image file signature for octet-stream upload.",
    };
  }
  return { valid: true };
}
