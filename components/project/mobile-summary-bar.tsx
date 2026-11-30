"use client";

import { useEffect, useState } from "react";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import { Separator } from "@/components/ui/separator";
import { Textarea } from "@/components/ui/textarea";
import { Label } from "@/components/ui/label";
import { BlurredPrice } from "@/components/ui/blurred-price";
import { getEffectiveIsPro } from "@/lib/auth/entitlements";
import { awaitsContractSum } from "@/lib/estimate/system-scope";
import { calcNarzuty } from "@/lib/pricing-calculations";
import { PriceAdjuster } from "@/components/project/price-adjuster";
import { OfferScopeSwitch } from "@/components/project/offer-scope-switch";
import {
  Sheet,
  SheetContent,
  SheetDescription,
  SheetHeader,
  SheetTitle,
  SheetTrigger,
} from "@/components/ui/sheet";
import {
  Calculator,
  Download,
  FileSpreadsheet,
  ChevronUp,
  ChevronDown,
  LayoutGrid,
} from "lucide-react";
import { toggleMaterialsOwnedByCustomer } from "@/app/dashboard/projects/[id]/actions";
import { updateProjectPdfNotes } from "@/app/dashboard/projects/[id]/_actions/project-meta";
import { joinOfferNotes, type OfferTerms } from "@/lib/offer-terms";
import { OfferTermsFields } from "@/components/project/offer-terms-fields";
import { ShoppingListDialog } from "@/components/project/shopping-list-dialog";
import { OfferStatusLine } from "@/components/project/offer-status-line";
import { useToast } from "@/hooks/use-toast";
import { useModalStore } from "@/hooks/use-modal-store";
import { useRouter } from "next/navigation";
import { notifyDataChanged } from "@/hooks/use-synced-action";
import { useKnrMultiplier } from "@/hooks/useKnrMultiplier";
import type { ProjectItem, ProjectWithRelations, Profile } from "@/lib/types/database";
import { ProfitabilityReportDialog } from "@/components/project/profitability-report-dialog";

interface MobileSummaryBarProps {
  project: ProjectWithRelations;
  items: ProjectItem[];
  profile?: Profile | null;
  onDownloadPDF?: () => Promise<void>;
  isDownloading?: boolean;
  pdfNotes?: string;
  onPdfNotesChange?: (notes: string) => void;
  offerTerms: OfferTerms;
  onOfferTermsChange: (terms: OfferTerms) => void;
  pricesAreBrutto?: boolean;
  vatRate?: number;
  colorMode?: boolean;
}

export function MobileSummaryBar({
  project,
  items,
  profile,
  onDownloadPDF,
  isDownloading = false,
  pdfNotes = "",
  onPdfNotesChange,
  offerTerms,
  onOfferTermsChange,
  pricesAreBrutto,
  vatRate: vatRateProp,
  colorMode,
}: MobileSummaryBarProps) {
  const [open, setOpen] = useState(false);

  // At the end of the estimate, the next upward drag opens the summary.
  // A tap on the bar still works. A sideways drag on the table does not.
  useEffect(() => {
    if (open) return;
    let lastX = 0;
    let lastY = 0;
    let pull = 0;
    let ignore = false;

    const atBottom = () => {
      const el = document.scrollingElement || document.documentElement;
      return el.scrollHeight - el.scrollTop - el.clientHeight <= 16;
    };

    const onStart = (e: TouchEvent) => {
      if (window.innerWidth >= 1024) return;
      const target = e.target as HTMLElement | null;
      ignore = Boolean(target?.closest("input, textarea, select, [role='dialog'], [role='listbox']"));
      const t = e.touches[0];
      lastX = t.clientX;
      lastY = t.clientY;
      pull = 0;
    };

    const onMove = (e: TouchEvent) => {
      if (ignore || window.innerWidth >= 1024) return;
      const t = e.touches[0];
      const dy = lastY - t.clientY;
      const dx = t.clientX - lastX;
      lastX = t.clientX;
      lastY = t.clientY;
      if (Math.abs(dx) > Math.abs(dy) || dy <= 0 || !atBottom()) {
        pull = 0;
        return;
      }
      pull += dy;
      if (pull >= 72) {
        pull = 0;
        setOpen(true);
      }
    };

    window.addEventListener("touchstart", onStart, { passive: true });
    window.addEventListener("touchmove", onMove, { passive: true });
    return () => {
      window.removeEventListener("touchstart", onStart);
      window.removeEventListener("touchmove", onMove);
    };
  }, [open]);
  const { toast } = useToast();
  const { onOpen } = useModalStore();
  const router = useRouter();
  const isPro = getEffectiveIsPro(profile);
  const { multiplier: knrMultiplier } = useKnrMultiplier();
  const isFinal = false;
  const vatRate = vatRateProp ?? project.vat_rate;
  const materialsOwnedByCustomer = project.materials_owned_by_customer;
  const regionName = project.regions?.name || "Brak";
  const regionModifier = project.regions?.price_modifier || 1.0;
  const matMarkupMult = 1 + (project.mat_markup_pct || 0) / 100;
  const labMarkupMult = 1 + (project.lab_markup_pct || 0) / 100;
  const complexityFactor = project.complexity_factor || 1.0;

  // Same factors as Podsumowanie: stawka is already in the stored labor, region once.
  // A kit header is not added on top of its lines. A lump sum is one piece.
  const parentIds = new Set(
    items.filter((item) => item.is_assembly_child).map((item) => item.parent_assembly_id).filter(Boolean),
  );
  let baseMaterialTotal = 0;
  let baseLaborTotal = 0;
  items.forEach((item) => {
    if (item.is_assembly_child) return;
    const pricedRows = parentIds.has(item.id)
      ? items.filter((child) => child.parent_assembly_id === item.id)
      : [item];
    for (const row of pricedRows) {
      if (awaitsContractSum(row.name, row.confidence_level)) continue;
      const qty = row.is_lump_sum ? 1 : row.quantity;
      const effectiveRegion = row.confidence_level === "manual" ? 1 : regionModifier;
      const matPrice = row.final_material_price ?? row.material_price ?? 0;
      const labPrice = row.final_labor_price ?? row.labor_price ?? 0;
      const suppressMaterial = materialsOwnedByCustomer || row.is_investor_material === true;
      if (!suppressMaterial) baseMaterialTotal += matPrice * qty * matMarkupMult;
      baseLaborTotal += labPrice * qty * effectiveRegion * labMarkupMult * complexityFactor;
    }
  });
  const adj = 1 + (project.adjustment_percentage || 0) / 100;
  const materialTotal = baseMaterialTotal * adj;
  const laborTotal = baseLaborTotal * adj;
  const { totalNarzuty } = calcNarzuty(laborTotal, materialTotal, {
    kpPercent: project.kp_percent || 0,
    zPercent: project.z_percent || 0,
    kzPercent: project.kz_percent || 0,
  });
  const subtotalWithNarzuty = materialTotal + laborTotal + totalNarzuty;
  const contingencyAmount = subtotalWithNarzuty * (project.contingency_pct || 0) / 100;
  const subtotal = subtotalWithNarzuty + contingencyAmount;
  const vatAmount = (subtotal * vatRate) / 100;
  const grandTotal = subtotal + vatAmount;
  const showBrutto = pricesAreBrutto ?? Boolean(project.brutto_mode);
  const headlineTotal = showBrutto ? grandTotal : subtotal;
  const headlineLabel = showBrutto ? "Suma brutto" : "Suma netto";

  const handleToggleMaterials = async (enabled: boolean) => {
    const result = await toggleMaterialsOwnedByCustomer(project.id, enabled);
    if (result?.error) {
      toast({ title: "Błąd", description: result.error, variant: "destructive" });
    } else {
      notifyDataChanged("materials-toggle");
      router.refresh();
    }
  };

  const handleExportPDF = async () => {
    if (onDownloadPDF) await onDownloadPDF();
  };

  const handleExportExcel = async () => {
    if (!isPro) {
      onOpen("proModal");
      return;
    }
    try {
      const { exportProjectToExcel } = await import("@/lib/utils/excel-export");
      const result = exportProjectToExcel(
        { ...project, brutto_mode: pricesAreBrutto ?? project.brutto_mode, expert_coloring: colorMode ?? project.expert_coloring },
        items,
        isPro,
        knrMultiplier,
      );

      // Save copy to project storage for client portal
      if (result?.buffer) {
        try {
          const base64 = btoa(String.fromCharCode(...new Uint8Array(result.buffer)));
          const { saveGeneratedDocumentToProject } = await import("@/app/dashboard/projects/[id]/document-actions");
          await saveGeneratedDocumentToProject(project.id, base64, result.storageName, "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet");
        } catch { /* non-critical */ }
      }

      toast({ title: "Sukces!", description: "Wyeksportowano do Excel" });
    } catch {
      toast({ title: "Błąd", description: "Nie udało się wyeksportować", variant: "destructive" });
    }
  };

  // Section breakdown
  const [showSections, setShowSections] = useState(false);
  const sectionBreakdown = (() => {
    const sections = new Map<string, number>();
    const parentIds = new Set(items.filter(i => i.is_assembly_child).map(i => i.parent_assembly_id).filter(Boolean));
    items.forEach(item => {
      if (item.is_assembly_child) return;
      const sec = item.section || "Inne";
      const prev = sections.get(sec) || 0;
      if (parentIds.has(item.id)) {
        const children = items.filter(c => c.parent_assembly_id === item.id);
        const childSum = children.reduce((acc, c) => {
          const cMat = materialsOwnedByCustomer ? 0 : (c.final_material_price ?? c.material_price ?? 0) * c.quantity;
          const cLab = (c.final_labor_price ?? c.labor_price ?? 0) * c.quantity * (c.confidence_level === "manual" ? 1 : regionModifier);
          return acc + (cMat + cLab);
        }, 0);
        sections.set(sec, prev + childSum * adj);
      } else {
        const mat = materialsOwnedByCustomer ? 0 : (item.final_material_price ?? item.material_price ?? 0) * item.quantity;
        const lab = (item.final_labor_price ?? item.labor_price ?? 0) * item.quantity * (item.confidence_level === "manual" ? 1 : regionModifier);
        sections.set(sec, prev + (mat + lab) * adj);
      }
    });
    return Array.from(sections.entries()).map(([name, total]) => ({ name, total })).sort((a, b) => b.total - a.total);
  })();
  const hasSections = sectionBreakdown.length > 1 || (sectionBreakdown.length === 1 && sectionBreakdown[0].name !== "Inne");

  return (
    <div className="fixed bottom-16 left-0 right-0 z-40 lg:hidden">
      {/* Collapsed bar - always visible */}
      <style dangerouslySetInnerHTML={{ __html: `
        @keyframes summaryPulse {
          0%, 100% { box-shadow: 0 -4px 16px rgba(59,130,246,0.15); border-color: rgb(96,165,250); }
          50% { box-shadow: 0 -4px 24px rgba(59,130,246,0.35); border-color: rgb(37,99,235); }
        }
      `}} />
      <Sheet open={open} onOpenChange={setOpen}>
        <SheetTrigger asChild>
          <button data-tour="tour-summary-mobile" className="w-full bg-gradient-to-r from-blue-50 via-white to-blue-50 dark:from-blue-950/30 dark:via-slate-900 dark:to-blue-950/30 border-t-2 border-blue-400 dark:border-blue-600 shadow-[0_-4px_16px_rgba(59,130,246,0.15)] dark:shadow-[0_-4px_16px_rgba(59,130,246,0.2)] px-4 pr-16 py-2.5 flex items-center justify-between gap-2 active:bg-blue-50 dark:active:bg-slate-800 transition-colors animate-[summaryPulse_2.5s_ease-in-out_infinite]">
            <div className="flex items-center gap-3">
              <div className="p-1.5 rounded-lg bg-blue-500 dark:bg-blue-600 animate-pulse">
                <Calculator className="w-4 h-4 text-white" />
              </div>
              <div className="text-left">
                <p className="text-[10px] text-muted-foreground leading-none mb-0.5">{isPro ? headlineLabel : `${headlineLabel} · PDF ze znakiem DEMO`}</p>
                <p className="text-xl font-extrabold text-blue-600 dark:text-blue-400 leading-none tracking-tight">
                  <BlurredPrice value={headlineTotal} isPro={isPro} />
                </p>
              </div>
            </div>
            <div className="flex items-center gap-2">
              {isFinal && (
                <Badge variant="outline" className="text-[10px] border-amber-400 text-amber-600 dark:text-amber-400">
                  🔒
                </Badge>
              )}
              <Badge variant="outline" className="text-[10px]">
                {items.length} poz.
              </Badge>
              <span className="flex flex-col items-center text-blue-600 dark:text-blue-400">
                <ChevronUp className="w-5 h-5" />
                <span className="text-[9px] font-medium leading-none">w górę</span>
              </span>
            </div>
          </button>
        </SheetTrigger>

        <SheetContent side="bottom" className="max-h-[85vh] overflow-y-auto rounded-t-2xl">
          <SheetHeader className="pb-3">
            <SheetTitle className="flex items-center gap-2 text-base">
              <Calculator className="w-5 h-5" />
              Podsumowanie
            </SheetTitle>
            <SheetDescription className="sr-only">
              Podsumowanie kosztorysu projektu wraz z opcjami eksportu.
            </SheetDescription>
          </SheetHeader>

          <div className="space-y-4">
            {/* Region */}
            <div className="bg-blue-50 dark:bg-blue-900/20 border border-blue-200 dark:border-blue-800 rounded-lg p-3 text-sm flex items-center justify-between">
              <span className="text-blue-700 dark:text-blue-300 font-medium">{regionName}</span>
              <Badge variant="outline" className="text-xs">×{regionModifier.toFixed(2)}</Badge>
            </div>

            {/* Materials toggle */}
            <div
              onClick={() => {
                if (isFinal) {
                  toast({
                    title: "Projekt zablokowany",
                    description: "Odblokuj projekt, aby zmienić ustawienia materiałów",
                    variant: "destructive",
                  });
                }
              }}
            >
              <OfferScopeSwitch
                laborOnly={materialsOwnedByCustomer}
                disabled={isFinal}
                onChange={handleToggleMaterials}
              />
            </div>

            {/* Price adjuster */}
            <PriceAdjuster
              projectId={project.id}
              basePrice={(showBrutto ? grandTotal : subtotal) / (adj || 1)}
              bruttoMode={showBrutto}
              initialAdjustment={project.adjustment_percentage || 0}
              isPro={isPro}
              disabled={isFinal}
              instanceId="mobile"
            />

            <Separator />

            <div className="space-y-2">
              {!materialsOwnedByCustomer && (
                <div className="flex justify-between text-sm">
                  <span className="text-muted-foreground">Materiały</span>
                  <span className="font-medium"><BlurredPrice value={materialTotal} isPro={isPro} /></span>
                </div>
              )}
              <div className="flex justify-between text-sm">
                <span className="text-muted-foreground">Robocizna</span>
                <span className="font-medium"><BlurredPrice value={laborTotal} isPro={isPro} /></span>
              </div>
              <div className="flex justify-between text-sm">
                <span className="text-muted-foreground">Netto</span>
                <span className="font-semibold"><BlurredPrice value={subtotal} isPro={isPro} /></span>
              </div>
              {hasSections && (
                <div className="pt-1">
                  <button
                    onClick={() => setShowSections(!showSections)}
                    className="flex items-center gap-1.5 text-xs text-purple-600 dark:text-purple-400 hover:text-purple-800 dark:hover:text-purple-300 w-full"
                  >
                    <LayoutGrid className="w-3 h-3" />
                    <span className="font-medium">Wg pomieszczeń</span>
                    {showSections ? <ChevronUp className="w-3 h-3 ml-auto" /> : <ChevronDown className="w-3 h-3 ml-auto" />}
                  </button>
                  {showSections && (
                    <div className="mt-1.5 space-y-1 pl-1 border-l-2 border-purple-200 dark:border-purple-800">
                      {sectionBreakdown.map((sec) => (
                        <div key={sec.name} className="flex justify-between items-center pl-2">
                          <span className="text-[11px] text-purple-700 dark:text-purple-300 truncate max-w-[120px]">{sec.name}</span>
                          <span className="text-[11px] font-medium text-purple-800 dark:text-purple-200">
                            <BlurredPrice value={sec.total} isPro={isPro} />
                          </span>
                        </div>
                      ))}
                    </div>
                  )}
                </div>
              )}
              <div className="flex justify-between text-sm">
                <span className="text-muted-foreground">{showBrutto ? `VAT (${vatRate}%)` : `VAT (${vatRate}%) nie wliczony`}</span>
                <span className="font-medium"><BlurredPrice value={vatAmount} isPro={isPro} /></span>
              </div>
              <Separator />
              <div className="flex justify-between items-center pt-1">
                <span className="font-bold">{headlineLabel}</span>
                <span className="text-xl font-bold text-blue-600 dark:text-blue-400">
                  <BlurredPrice value={headlineTotal} isPro={isPro} className="text-xl" />
                </span>
              </div>
            </div>

            <div className="grid grid-cols-2 gap-2">
              <Button
                onClick={handleExportPDF}
                disabled={isDownloading}
                className="bg-gradient-to-r from-orange-500 to-amber-500 hover:from-orange-600 hover:to-amber-600 text-white shadow-lg"
                size="lg"
              >
                <Download className="w-4 h-4 mr-1.5" />
                {isDownloading ? "..." : (isPro ? "PDF" : "PDF (Demo)")}
              </Button>
              <Button
                onClick={handleExportExcel}
                disabled={isDownloading}
                className="bg-gradient-to-r from-green-500 to-emerald-500 hover:from-green-600 hover:to-emerald-600 text-white shadow-lg"
                size="lg"
              >
                <FileSpreadsheet className="w-4 h-4 mr-1.5" />
                Excel{isPro ? "" : " (PRO)"}
              </Button>
            </div>

            <div className="space-y-2">
              <p className="text-[11px] text-slate-500">
                {offerTerms.depositPercent
                  ? `Zaliczka ${offerTerms.depositPercent}% · ${((headlineTotal * offerTerms.depositPercent) / 100).toFixed(2)} zł · ważna ${offerTerms.validDays} dni`
                  : `Oferta ważna ${offerTerms.validDays} dni`}
              </p>
              <OfferStatusLine projectId={project.id} />
              <ShoppingListDialog
                projectId={project.id}
                items={items}
                materialsOwnedByCustomer={materialsOwnedByCustomer}
              />
              <OfferTermsFields
                idPrefix="mobile-offer"
                terms={offerTerms}
                onChange={onOfferTermsChange}
                disabled={isDownloading}
                onBlur={() => { void updateProjectPdfNotes(project.id, joinOfferNotes(offerTerms, pdfNotes)); }}
              />
              <Label htmlFor="summary-mobile-remarks" className="text-sm">Uwagi do kosztorysu</Label>
              <Textarea
                id="summary-mobile-remarks"
                name="summary-mobile-remarks"
                placeholder="Np. Cena nie zawiera robót przygotowawczych..."
                value={pdfNotes}
                onChange={(e) => onPdfNotesChange?.(e.target.value)}
                onBlur={() => { void updateProjectPdfNotes(project.id, joinOfferNotes(offerTerms, pdfNotes)); }}
                className="min-h-[60px] text-sm"
                disabled={isDownloading}
              />
            </div>

            <div className="pb-4">
              <ProfitabilityReportDialog projectId={project.id} projectName={project.name} isPro={isPro} />
            </div>
          </div>
        </SheetContent>
      </Sheet>
    </div>
  );
}
