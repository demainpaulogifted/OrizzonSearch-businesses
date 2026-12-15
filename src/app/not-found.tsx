import { ButtonLink, Card } from "@/components/ui";

export default function NotFound() {
  return (
    <div className="mx-auto max-w-xl px-4 py-16">
      <Card className="p-8 text-center">
        <p className="text-5xl font-black text-brand-600">404</p>
        <h1 className="mt-2 text-xl font-extrabold text-navy-900">Page not found</h1>
        <p className="mt-2 text-sm text-navy-600">The page you are looking for does not exist or is not available to you.</p>
        <ButtonLink href="/" className="mt-6">Back to home</ButtonLink>
      </Card>
    </div>
  );
}