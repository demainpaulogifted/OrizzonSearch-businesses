import { z } from "zod";

export const loginSchema = z.object({
  email: z.email("Enter a valid email address."),
  password: z.string().min(8, "Password must be at least 8 characters."),
});

export const signupSchema = loginSchema.extend({
  fullName: z.string().trim().min(2, "Enter your full name.").max(120),
});

export const profileSchema = z.object({
  fullName: z.string().trim().min(2, "Enter your full name.").max(120),
  phone: z.string().trim().max(30).optional().or(z.literal("")),
});

export type ActionState = {
  ok: boolean;
  message: string | null;
  error: string | null;
};

export const initialActionState: ActionState = { ok: false, message: null, error: null };