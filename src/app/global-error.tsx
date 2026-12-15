"use client";

export default function GlobalError({ reset }: { error: Error & { digest?: string }; reset: () => void }) {
  return (
    <html lang="en">
      <body style={{ fontFamily: "system-ui", padding: "4rem 1rem", textAlign: "center" }}>
        <h1>OrizzonSearch Business hit a critical error</h1>
        <p>Please refresh the page.</p>
        <button onClick={reset} style={{ marginTop: 16, padding: "8px 16px" }}>Refresh</button>
      </body>
    </html>
  );
}