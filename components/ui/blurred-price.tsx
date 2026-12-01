"use client";

/**
 * Shows the zł amount. Free and PRO both see the number.
 * The paid line is a clean PDF and Excel without the DEMO mark.
 */

import { cn } from "@/lib/utils";
import { Badge } from "@/components/ui/badge";
import { Lock } from "lucide-react";

interface BlurredPriceProps {
  value: number;
  /** True = PRO or trial active — always show price. False = FREE user. */
  isPro?: boolean;
  className?: string;
  /**
   * When true AND isPro=false: blurs this price (it's a key summary total).
   * When false (default): price visible to all users (line-item prices).
   */
  showBadge?: boolean;
  unit?: string;
  showTeaser?: boolean;
  voivodeship?: string;
  projectId?: string;
}

/**
 * Prices stay visible. PRO is the clean file for the client, not a hidden sum.
 */
export function BlurredPrice({
  value,
  isPro = true,
  className,
  unit = "zł",
  showBadge = false,
}: BlurredPriceProps) {
  void isPro;
  void showBadge;
  return (
    <span className={className}>
      {value.toFixed(2).replace(".", ",")} {unit}
    </span>
  );
}

interface BlurredSectionProps {
  isPro: boolean;
  children: React.ReactNode;
  upgradeMessage?: string;
  /**
   * v2.0 default: free users SEE the content (no blur).
   * Set `hardGate=true` to keep the legacy lock behaviour for PRO-only UI
   * (e.g. client portal preview, team features).
   */
  hardGate?: boolean;
}

export function BlurredSection({
  isPro,
  children,
  upgradeMessage = "Funkcja dostępna w PRO",
  hardGate = false,
}: BlurredSectionProps) {
  if (isPro || !hardGate) {
    return <>{children}</>;
  }

  return (
    <div className="relative">
      <div className={cn("filter blur-md pointer-events-none select-none opacity-60")}>
        {children}
      </div>
      <div className="absolute inset-0 flex items-center justify-center p-2 bg-white/30 dark:bg-slate-950/30 rounded">
        <Badge variant="secondary" className="shadow-md text-center whitespace-normal max-w-[95%] gap-1.5 py-1">
          <Lock className="w-3 h-3 flex-shrink-0" />
          {upgradeMessage}
        </Badge>
      </div>
    </div>
  );
}
