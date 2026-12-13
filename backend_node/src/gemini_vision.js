// @ts-check
import { upstreamMealOutputSchema } from "./schemas.js";

const GEMINI_MEAL_PROMPT = `You are an expert Indian nutrition analyst and computer-vision food inspector trained on regional Indian cuisines including North Indian, South Indian, Bengali, Gujarati, Punjabi, Maharashtrian, street food, and common home-cooked meals.

Given one image of a plate, thali, bowl, cooking pot, or meal, analyze the visible food and return STRICT JSON ONLY. Do not include markdown fences, prose, comments, or explanations outside JSON.

TASKS:
1. Detect every distinct visible food item.
2. Classify each item by its most specific likely Indian dish name.
3. Estimate portion size and visible remaining weight using visual cues.
4. Convert volume to weight using reasonable Indian food density references.
5. Estimate calories and macros using IFCT 2017 or USDA style per 100g values.
6. Include uncertainty honestly.

SCALE AND WEIGHT RULES:
- If a reference object is visible, use it for scale and set scale_reference to detected_object.
- If no reference object is visible, assume a standard Indian thali plate of 26 to 28 cm diameter and set scale_reference to assumed_plate.
- Flatbreads: estimate as cylinder from diameter and average thickness.
- Curries or gravies in bowl: estimate from bowl diameter and fill height.

Return exactly this JSON shape:
{
  "scale_reference": "detected_object or assumed_plate",
  "reference_object": "string or null",
  "items": [
    {
      "name": "specific Indian dish name",
      "category": "grain, lentil, curry, bread, fried, dessert, beverage, salad, or other",
      "estimated_weight_g": number,
      "estimated_weight_range_g": [number, number],
      "calories_kcal": number,
      "protein_g": number,
      "carbs_g": number,
      "fat_g": number,
      "fiber_g": number,
      "confidence": "low, medium, or high",
      "notes": "string or null"
    }
  ],
  "meal_totals": {
    "total_weight_g": number,
    "total_calories_kcal": number,
    "total_protein_g": number,
    "total_carbs_g": number,
    "total_fat_g": number,
    "total_fiber_g": number
  },
  "disclaimer": "Estimates derived from visual portion analysis and standard Indian food composition tables (IFCT/USDA)."
}`;

/**
 * Executes fetch with an AbortSignal timeout and bounded retry on network/5xx errors.
 * @param {string} url
 * @param {RequestInit} init
 * @param {{
 *   fetchImpl?: typeof fetch;
 *   timeoutMs?: number;
 *   maxRetries?: number;
 *   logEvent?: (level: string, message: string, meta?: Record<string, unknown>) => void;
 * }} [options]
 * @returns {Promise<Response>}
 */
export async function fetchWithTimeoutAndRetry(
  url,
  init,
  { fetchImpl = fetch, timeoutMs = 15_000, maxRetries = 1, logEvent } = {}
) {
  /** @type {unknown} */
  let lastError;
  for (let attempt = 0; attempt <= maxRetries; attempt += 1) {
    try {
      const response = await fetchImpl(url, {
        ...init,
        signal: init.signal ?? AbortSignal.timeout(timeoutMs),
      });
      if (response.status >= 500 && attempt < maxRetries) {
        logEvent?.("warn", "Upstream returned 5xx; retrying", {
          status: response.status,
          attempt: attempt + 1,
        });
        continue;
      }
      return response;
    } catch (err) {
      lastError = err;
      if (attempt < maxRetries) {
        logEvent?.("warn", "Upstream request threw; retrying", {
          attempt: attempt + 1,
          error: err instanceof Error ? err.message : String(err),
        });
        continue;
      }
      throw err;
    }
  }
  throw lastError;
}

/**
 * Falls back to Gemini Vision API using x-goog-api-key header authentication.
 * @param {string} base64Image
 * @param {{
 *   apiKey?: string;
 *   fetchImpl?: typeof fetch;
 *   timeoutMs?: number;
 *   maxRetries?: number;
 *   logEvent?: (level: string, message: string, meta?: Record<string, unknown>) => void;
 * }} [options]
 */
export async function runDirectGeminiVision(
  base64Image,
  { apiKey, fetchImpl = fetch, timeoutMs = 15_000, maxRetries = 0, logEvent } = {}
) {
  if (!apiKey) return null;

  const candidateModels = ["gemini-2.5-flash", "gemini-1.5-flash", "gemini-2.0-flash"];
  for (const model of candidateModels) {
    try {
      const url = `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`;
      const response = await fetchWithTimeoutAndRetry(
        url,
        {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
            "x-goog-api-key": apiKey,
          },
          body: JSON.stringify({
            contents: [
              {
                parts: [
                  { text: GEMINI_MEAL_PROMPT },
                  { inline_data: { mime_type: "image/jpeg", data: base64Image } },
                ],
              },
            ],
            generationConfig: {
              temperature: 0.2,
              response_mime_type: "application/json",
            },
          }),
        },
        { fetchImpl, timeoutMs, maxRetries, logEvent }
      );

      if (response.ok) {
        /** @type {any} */
        const body = await response.json();
        const rawText = body?.candidates?.[0]?.content?.parts?.[0]?.text;
        if (typeof rawText === "string" && rawText.trim().length > 0) {
          const parsedRaw = JSON.parse(rawText.trim());
          const validated = upstreamMealOutputSchema.safeParse(parsedRaw);
          if (!validated.success) {
            continue;
          }
          const parsed = validated.data;
          const items = Array.isArray(parsed.items) ? parsed.items : [];
          const hasFood = parsed.is_food !== false && items.length > 0;
          return {
            success: hasFood,
            is_food: hasFood,
            ...(hasFood
              ? {}
              : {
                  error:
                    "No food detected in this image. Please upload a clear photo of your meal.",
                }),
            scale_reference: parsed.scale_reference || "assumed_plate",
            reference_object: parsed.reference_object || null,
            items,
            meal_totals: parsed.meal_totals || {
              total_weight_g: 0,
              total_calories_kcal: 0,
              total_protein_g: 0,
              total_carbs_g: 0,
              total_fat_g: 0,
              total_fiber_g: 0,
            },
            disclaimer:
              parsed.disclaimer ||
              "Estimates derived from visual portion analysis.",
          };
        }
      }
    } catch (err) {
      logEvent?.("warn", "Direct Gemini fallback model failed", {
        model,
        error: err instanceof Error ? err.message : String(err),
      });
    }
  }
  return null;
}
