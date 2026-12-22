# Run from the application folder: Rscript tests/check_inputs.R
read_result <- function(x) read.csv(file.path("data",paste0(x,".csv")),stringsAsFactors=FALSE)
arms <- c("Placebo","Methylcobalamin")
primary <- read_result("primary_risks")
effects <- read_result("effects")
scenarios <- read_result("scenarios")
grade <- subset(read_result("hfs"),section=="Final HFS grade")
cycle <- read_result("cycles")
severity <- read_result("safety_severity")
safety <- read_result("safety_category")
surv <- read_result("survival")
surv_counts <- read_result("survival_counts")
qol <- read_result("qol_adjusted")
qol_contrast <- read_result("qol_contrasts")
manifest <- read_result("manifest")
nrow_expected <- c(disposition=9,baseline=29,baseline_categories=42,primary_risks=4,
                   effects=6,cmh=1,scenarios=4,hfs=18,cycles=64,onset=3,qol_observed=18,
                   qol_adjusted=4,qol_contrasts=2,qol_tests=2,survival=8,survival_counts=16,
                   safety_category=60,safety_severity=160,manifest=12)
stopifnot(all(vapply(names(nrow_expected),function(x)nrow(read_result(x)),integer(1))==nrow_expected))
stopifnot(all(file.exists(file.path("www/tlf",manifest$file))), length(unique(manifest$id))==12)
stopifnot(all(file.exists(file.path("www/figures",paste0(c("F14.2.1","F14.2.2","F14.2.3"),".webp")))))
p <- subset(primary,population=="ITT")
stopifnot(identical(p$arm,arms),all(p$n==117),all(p$events==c(34,17)),all(p$missing==0))
stopifnot(all(abs(p$events/p$n*100-p$observed_pct)<.051))
stopifnot(all(tapply(grade$n,grade$arm,sum)==117))
for(a in arms) stopifnot(sum(subset(grade,arm==a & category %in% c("Grade 2","Grade 3"))$n)==p$events[p$arm==a])
stopifnot(all(effects$lower<=effects$estimate & effects$upper>=effects$estimate))
adj <- subset(effects,population=="ITT" & method=="Adjusted" & measure=="RD")
stopifnot(adj$estimate==-14.45,adj$lower==-24.72,adj$upper==-4.17)
stopifnot(all(abs(100*(scenarios$methyl_events-scenarios$placebo_events)/scenarios$n_per_arm-scenarios$rd_pp)<.0051))
stopifnot(all(abs(scenarios$methyl_events/scenarios$placebo_events-scenarios$rr)<.00051))
for(a in arms) for(i in 1:8) {
  z <- subset(cycle,arm==a & cycle==i); n <- setNames(z$n,z$grade)
  stopifnot(n["Grade 2+"]==n["Grade 2"]+n["Grade 3"],n["Any HFS"]>=n["Grade 2+"])
}
stopifnot(all(aggregate(n~category+arm,severity,sum)$n==117))
for(i in seq_len(nrow(safety))){
  r<-safety[i,]; z<-subset(severity,category==r$category & arm==r$arm)
  limit<-if(r$threshold=="Grade 3+") 3 else 1
  stopifnot(sum(z$n[z$grade>=limit])==r$n)
}
stopifnot(all(surv$lower<=surv$estimate & surv$upper>=surv$estimate))
for(a in arms) for(e in unique(surv$endpoint)){
  z<-subset(surv_counts,arm==a & endpoint==e)
  stopifnot(sum(z$n[z$statistic %in% c("Observed events, n","Censored participants, n")])==117)
}
stopifnot(all(qol$lower<=qol$mean & qol$upper>=qol$mean),all(qol_contrast$lower<=qol_contrast$estimate & qol_contrast$upper>=qol_contrast$estimate))
cat("PASS: aggregate input checks and source asset presence. No independent refitting of models.\n")
