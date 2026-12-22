# GLORIOUS | Aggregate trial results explorer
# Run from this application directory: shiny::runApp(".")
library(shiny)
library(ggplot2)

read_result <- function(name) {
  read.csv(file.path("data", paste0(name, ".csv")),
           stringsAsFactors = FALSE, check.names = FALSE)
}
d <- setNames(lapply(c("disposition", "baseline", "baseline_categories",
                       "primary_risks", "effects", "cmh", "scenarios",
                       "hfs", "cycles", "onset", "qol_observed", "qol_adjusted",
                       "qol_contrasts", "qol_tests", "survival", "survival_counts",
                       "safety_category", "safety_severity", "manifest"),
                     read_result),
              c("disposition", "baseline", "baseline_categories",
                "primary_risks", "effects", "cmh", "scenarios", "hfs", "cycles",
                "onset", "qol_observed", "qol_adjusted", "qol_contrasts",
                "qol_tests", "survival", "survival_counts", "safety_category",
                "safety_severity", "manifest"))
arm_levels <- c("Placebo", "Methylcobalamin")
arm_colors <- c(Placebo = "#8993A5", Methylcobalamin = "#793A62")
grade_colors <- c("0" = "#DCE2E6", "1" = "#9AAFB4", "2" = "#E9B872",
                  "3" = "#B96276", "4" = "#793A62")
visits <- c("Baseline", "End of cycle 4", "End of treatment")

# UI helpers. All charts display aggregate values, not individual records.
section_header <- function(kicker, title, description) {
  div(class = "section-heading", div(class = "eyebrow", kicker),
      h1(title), p(description))
}
panel_card <- function(title, ..., subtitle = NULL) {
  div(class = "panel-card", h3(title),
      if (!is.null(subtitle)) p(class = "muted", subtitle), ...)
}
notice <- function(...) div(class = "notice", icon("info-circle"), div(...))
metric <- function(label, value, detail) {
  div(class = "metric", div(class = "metric-label", label),
      div(class = "metric-value", value), div(class = "metric-detail", detail))
}
source_link <- function(id) {
  tags$a(class = "source-link", href = paste0("tlf/", id, ".pdf"),
         target = "_blank", rel = "noopener", paste("Source", id), "↗")
}
fmt <- function(x, digits = 2) formatC(x, format = "f", digits = digits)
ci <- function(x, lo, hi, digits = 2) {
  paste0(fmt(x, digits), " (", fmt(lo, digits), ", ", fmt(hi, digits), ")")
}
nice_arm <- function(x) factor(x, levels = arm_levels)
chart_theme <- function() {
  theme_minimal(base_size = 13) +
    theme(panel.grid.minor = element_blank(), panel.grid.major.x = element_blank(),
          axis.title = element_text(color = "#58616D", size = 11),
          axis.text = element_text(color = "#394352"),
          legend.position = "top", legend.title = element_blank(),
          plot.background = element_rect(fill = "white", color = NA),
          plot.margin = margin(8, 18, 8, 8))
}
cols <- function(...) scale_fill_manual(values = arm_colors, ...)
lines <- function(...) scale_color_manual(values = arm_colors, ...)
table_names <- function(x, names) { names(x) <- names; x }
bar_compare <- function(x, ylab = "Participants (%)", upper = 100) {
  x$arm <- nice_arm(x$arm)
  x$category <- factor(x$category, levels = rev(unique(x$category)))
  ggplot(x, aes(category, value, fill = arm)) +
    geom_col(position = position_dodge(width = .8), width = .65) +
    coord_flip() + cols() + labs(x = NULL, y = ylab) +
    scale_y_continuous(limits = c(0, upper), expand = expansion(mult = c(0, .02))) +
    chart_theme() + theme(panel.grid.major.y = element_blank(),
                          panel.grid.major.x = element_line(color = "#EEF0F2"))
}
# Render original SAS output as an image, with exact source PDF linked.
figure_view <- function(id, alt) {
  tags$img(class = "sas-figure", src = paste0("figures/", id, ".webp"), alt = alt)
}
primary <- subset(d$effects, population == "ITT" & method == "Adjusted" & measure == "RD")
rr <- subset(d$effects, population == "ITT" & method == "Adjusted" & measure == "RR")

ui <- navbarPage(
  title = div(class = "brand", span(class = "brand-mark", "G"), span("GLORIOUS", tags$small("Trial results explorer"))),
  id = "navigation", selected = "Overview", collapsible = TRUE, fluid = TRUE,
  header = tags$head(
    tags$meta(name = "viewport", content = "width=device-width, initial-scale=1"),
    tags$link(rel = "stylesheet", type = "text/css", href = "style.css")
  ),
  footer = div(class = "site-footer",
               span("GLORIOUS · Independent public-data re-analysis · Sara Berberi"),
               tags$a(href = "https://doi.org/10.5061/dryad.gmsbcc31k", target = "_blank",
                      rel = "noopener", "Source data DOI ↗")),
  tabPanel("Overview", value = "Overview",
    div(class = "page",
        section_header("Independent re-analysis | Phase III randomized trial",
                       "Can methylcobalamin reduce hand-foot syndrome?",
                       "HER2-negative early breast cancer · Adjuvant capecitabine · Multicentre, double-blind, placebo-controlled"),
        fluidRow(column(4, metric("Randomized participants", "234", "117 per arm · 7 study centres")),
                 column(4, metric("Adjusted risk difference", paste0(fmt(primary$estimate), " pp"),
                                  paste("95% CI", fmt(primary$lower), "to", fmt(primary$upper)))),
                 column(4, metric("Adjusted risk ratio", fmt(rr$estimate, 3),
                                  paste("95% CI", fmt(rr$lower, 3), "to", fmt(rr$upper, 3))))),
        fluidRow(column(7, panel_card("Primary endpoint: grade ≥2 HFS",
                                     subtitle = "Observed incidence, ITT population",
                                     plotOutput("overview_risks", height = "270px"), source_link("T14.2.1"))),
                 column(5, panel_card("Trial design",
                                      div(class = "trial-flow",
                                          div(class = "flow-node", strong("234 randomized"), span("1:1 allocation")),
                                          div(class = "flow-arms",
                                              div(class = "flow-node placebo", strong("117"), span("Placebo + capecitabine")),
                                              div(class = "flow-node treatment", strong("117"), span("Methylcobalamin + capecitabine"))),
                                          div(class = "flow-node", strong("234 ITT"), span("230 adherence-based reconstructed PP"))),
                                      p(class = "muted", "Treatment up to 8 cycles of 21 days; 0.5 mg methylcobalamin three times daily versus matching placebo."),
                                      source_link("T14.1.1")))),
        panel_card("Analysis population and disposition", tableOutput("disposition"), source_link("T14.1.1"),
                   notice("The PP population is reconstructed using recorded compliance ≥80%; full protocol deviations and actual treatment receipt could not be verified.")),
        panel_card("Re-analysis workflow",
                   div(class = "pipeline", lapply(c("Public trial data","SDTM-style datasets","ADaM datasets","SAS analysis & TLFs","Aggregate Shiny explorer"),
                       function(x) div(class = "pipeline-step", x))),
                   p(class = "muted", "Public-data portfolio project. SAP v1.0 was written for the independent re-analysis after the original trial results were published. Structural QC is documented; independent replication of all final estimates is not claimed.")))),
  tabPanel("Baseline", value = "Baseline",
    div(class = "page", section_header("ITT population | N = 234", "Baseline characteristics",
                                      "Compare randomized arms descriptively. No tests of baseline imbalance."),
        panel_card("Explore baseline composition",
                   selectInput("baseline_section", "Characteristic", choices = unique(d$baseline_categories$section),
                               selected = "TNM stage"),
                   plotOutput("baseline_plot", height = "380px"),
                   tableOutput("baseline_selected")),
        panel_card("Full baseline table", tableOutput("baseline"), source_link("T14.1.2")))),
  tabPanel("Efficacy", value = "Efficacy",
    div(class = "page", section_header("Primary endpoint | Treatment-policy estimand",
                                      "Efficacy and sensitivity", "Occurrence of grade ≥2 HFS during capecitabine treatment; methylcobalamin minus placebo."),
        fluidRow(column(6, panel_card("Treatment risks",
                                     radioButtons("population", "Analysis population", c("ITT", "Reconstructed PP"), inline = TRUE),
                                     radioButtons("risk_type", "Risk estimate", c("Standardized", "Observed"), inline = TRUE),
                                     plotOutput("primary_plot", height = "300px"), tableOutput("primary_table"))),
                 column(6, panel_card("Treatment effect and 95% CI",
                                      radioButtons("effect_measure", "Effect measure",
                                                   c("Risk difference (pp)" = "RD", "Risk ratio" = "RR"), inline = TRUE),
                                      plotOutput("effect_plot", height = "300px"), tableOutput("effect_table")))),
        notice("Primary estimate: adjusted ITT risk difference. Standardization accounts for hormone receptor status and study centre. Adjusted confidence intervals use robust analytical variance estimation rather than the bootstrap specified in SAP v1.0 (documented in Table 14.2.1). The reconstructed PP analysis is supportive; observed PP risk percentages are derived from the displayed counts."),
        panel_card("Non-HFS modification scenarios",
                   subtitle = "Sensitivity scenarios reassign only affected non-events; crude effects, no confidence intervals.",
                   radioButtons("scenario_measure","Effect measure", c("Risk difference (pp)" = "RD", "Risk ratio" = "RR"), inline = TRUE),
                   plotOutput("scenarios_plot", height = "340px"), tableOutput("scenarios"),
                   source_link("T14.2.2")),
        panel_card("Original-method supporting analysis",
                   p(strong("Stratified CMH p = 0.0033"), " (one-sided, continuity-corrected)."),
                   p("No missing primary endpoints in either randomized arm. The adjusted analysis is the primary result of this re-analysis."),
                   source_link("T14.2.1")))),
  tabPanel("HFS", value = "HFS",
    div(class = "page", section_header("Supportive analyses | ITT", "HFS severity and treatment modification",
                                      "Adjudicated maximum grade, recorded dose modifications and case-only onset summaries."),
        fluidRow(column(6, panel_card("Final adjudicated HFS grade", plotOutput("hfs_grade", height = "330px"), tableOutput("hfs_grade_table"))),
                 column(6, panel_card("HFS-related capecitabine modification", plotOutput("hfs_mod", height = "330px"), tableOutput("hfs_mod_table")))),
        panel_card("Recorded HFS counts by cycle",
                   selectInput("cycle_grade", "Recorded grade category", choices = unique(d$cycles$grade), selected = "Grade 2+"),
                   plotOutput("cycle_plot", height = "340px"), tableOutput("cycle_table"),
                   notice("Counts are NOT incidence rates. Cycle-specific assessment availability is unknown. Recorded zeros do not establish absence of HFS; participants can contribute to multiple cycles.")),
        panel_card("Observed onset days among grade ≥2 HFS cases", tableOutput("onset"),
                   notice("Case-only descriptive summaries. Event-free censoring times are unavailable; no time-to-HFS Kaplan–Meier analysis was performed."), source_link("T14.2.3")))),
  tabPanel("Quality of life", value = "Quality of life",
    div(class = "page", section_header("Supportive patient-reported outcomes", "Quality of life",
                                      "Adjusted HF-QoL means and treatment contrasts; observed source-reported totals."),
        fluidRow(column(7, panel_card("Adjusted HF-QoL profile",
                                     subtitle = "MMRM least-squares means with pointwise 95% confidence intervals",
                                     plotOutput("qol_adjusted", height = "330px"), tableOutput("qol_adj_table"), source_link("F14.2.1"))),
                 column(5, panel_card("Adjusted treatment differences",
                                      plotOutput("qol_diff", height = "330px"), tableOutput("qol_diff_table"), tableOutput("qol_tests")))),
        notice("HF-QoL: higher scores indicate greater impairment. The model adjusts for baseline HF-QoL, HR status and study centre. Available participants: 116/117 placebo; 114/117 methylcobalamin. P-values are nominal; no multiplicity adjustment."),
        panel_card("Observed questionnaire scores",
                   selectInput("instrument", "Instrument", choices = unique(d$qol_observed$instrument)),
                   plotOutput("qol_observed", height = "340px"), tableOutput("qol_obs_table"),
                   notice("Observed results are mean (SD). EORTC QLQ-C30 and BR23 totals are source-reported with unverified scoring; do not interpret them as validated scale scores."),
                   source_link("T14.2.4")))),
  tabPanel("Survival", value = "Survival",
    div(class = "page", section_header("Supportive outcomes | ITT", "Survival outcomes",
                                      "Kaplan–Meier estimates using released follow-up dates. Few events limit interpretation."),
        panel_card("Select endpoint", radioButtons("surv_endpoint", NULL,
                  choices = unique(d$survival$endpoint), inline = TRUE)),
        fluidRow(column(8, panel_card("Original SAS Kaplan–Meier figure", uiOutput("surv_figure"))),
                 column(4, panel_card("Event and censoring counts", tableOutput("surv_events"),
                                      notice("Median survival was not reached for either endpoint in either group.")))),
        panel_card("One- and two-year survival",
                   plotOutput("surv_milestones", height = "330px"), tableOutput("surv_table"), source_link("T14.2.5"),
                   notice("Pointwise 95% log-log CIs; no confirmatory survival claim. DFS censoring based on released follow-up dates, not full original protocol rules.")))),
  tabPanel("Safety", value = "Safety",
    div(class = "page", section_header("Participants with available safety data | N = 234", "Recorded non-HFS toxicities",
                                      "Maximum recorded CTCAE grades across 15 toxicity categories, by randomized treatment."),
        notice("Protocol-defined safety population and treatment-emergent timing cannot be established. These are recorded grades, not adjudicated treatment-emergent adverse events."),
        fluidRow(column(7, panel_card("Toxicity frequency",
                                     radioButtons("threshold", "Recorded severity", choices = unique(d$safety_category$threshold), inline = TRUE),
                                     plotOutput("safety_plot", height = "570px"), tableOutput("safety_counts"), source_link("T14.3.1"))),
                 column(5, panel_card("Maximum grade distribution",
                                      selectInput("toxicity", "Toxicity category", choices = unique(d$safety_severity$category)),
                                      plotOutput("severity", height = "290px"), tableOutput("severity_table"),
                                      p(class = "muted", "Overall maximum is the highest grade across all 15 categories."), source_link("T14.3.2")))))),
  tabPanel("TLF archive", value = "TLF archive",
    div(class = "page", section_header("Traceability", "Source tables and figures",
                                      "All nine SAS tables and three figures supplied for this portfolio application."),
        panel_card("Original SAS reports",
                   selectInput("archive_section", "Filter", choices = c("All", unique(d$manifest$section))),
                   uiOutput("archive")),
        panel_card("Methods and limitations",
                   tags$ul(tags$li("Independent re-analysis of a published randomized trial; no patient-level data embedded in this app."),
                           tags$li("Aggregate CSVs transcribed or parsed from the supplied SAS PDFs, preserving displayed rounding. No model is refitted in Shiny."),
                           tags$li("Adjusted confidence intervals use robust analytical variance estimation instead of planned bootstrap (SAP deviation)."),
                           tags$li("Reconstructed PP is adherence-based, not verified against every original protocol criterion."),
                           tags$li("Cycle-specific assessment denominators, HFS noncase censoring times, and actual randomized dose receipt are unavailable."),
                           tags$li("Recorded toxicity summaries do not establish treatment-emergent timing."),
                           tags$li("Secondary outcomes are supportive or exploratory, without multiplicity-adjusted inference."),
                           tags$li("Structural checks and aggregate consistency checks do not substitute for independent model replication.")),
                   tags$a(href = "https://doi.org/10.5061/dryad.gmsbcc31k", target = "_blank", rel = "noopener", "Public source dataset (Dryad) ↗"))))
)
server <- function(input, output, session) {
  tbl <- function(x) renderTable(x, striped = TRUE, bordered = FALSE, spacing = "s", rownames = FALSE, digits = 3)
  display_3 <- function(x) table_names(x, c("Section","Statistic","Placebo (N=117)","Methylcobalamin (N=117)","Total (N=234)"))
  riskplot <- function(x, field) {
    x$arm <- nice_arm(x$arm); x$value <- x[[field]]
    ggplot(x, aes(arm, value, fill = arm)) + geom_col(width = .55, show.legend = FALSE) +
      geom_text(aes(label = paste0(fmt(value), "%")), vjust = -.5, size = 5, fontface = "bold") +
      cols() + scale_y_continuous(limits = c(0, 40), expand = expansion(mult = c(0, .05))) +
      labs(x = NULL, y = "Risk (%)") + chart_theme()
  }
  output$overview_risks <- renderPlot(riskplot(subset(d$primary_risks, population == "ITT"), "observed_pct"), res = 110)
  output$disposition <- tbl(display_3(d$disposition))
  output$baseline <- tbl(display_3(d$baseline))
  output$baseline_plot <- renderPlot({
    x <- subset(d$baseline_categories, section == input$baseline_section)
    x$value <- x$percent; bar_compare(x)
  }, res = 110)
  output$baseline_selected <- renderTable({
    x <- subset(d$baseline, section == input$baseline_section)
    table_names(x[, -1], c("Category","Placebo","Methylcobalamin","Total"))
  }, striped = TRUE)
  selected_risks <- reactive(subset(d$primary_risks, population == input$population))
  output$primary_plot <- renderPlot(riskplot(selected_risks(), if (input$risk_type == "Standardized") "standardized_pct" else "observed_pct"), res = 110)
  output$primary_table <- renderTable({
    x <- selected_risks()
    data.frame(Arm = x$arm, "Events/N" = paste(x$events, x$n, sep = "/"),
               "Observed (%)" = fmt(x$observed_pct), "Standardized (%)" = fmt(x$standardized_pct),
               check.names = FALSE)
  }, striped = TRUE)
  selected_effects <- reactive({
    x <- subset(d$effects, population == input$population & measure == input$effect_measure)
    x$method <- factor(x$method, levels = c("Unadjusted","Adjusted"))
    x
  })
  output$effect_plot <- renderPlot({
    x <- selected_effects()
    null <- if (input$effect_measure == "RD") 0 else 1
    ggplot(x, aes(estimate, method)) + geom_vline(xintercept = null, linetype = 2, color = "#8B929A") +
      geom_segment(aes(x = lower, xend = upper, yend = method), linewidth = 1.1, color = "#793A62") +
      geom_point(size = 4, color = "#793A62") +
      labs(x = if (null == 0) "Risk difference (percentage points)" else "Risk ratio", y = NULL) +
      expand_limits(x = null) + chart_theme()
  }, res = 110)
  output$effect_table <- renderTable({
    x <- selected_effects(); digits <- if (input$effect_measure == "RD") 2 else 3
    data.frame(Method = as.character(x$method), "Estimate (95% CI)" = ci(x$estimate,x$lower,x$upper,digits), check.names = FALSE)
  }, striped = TRUE)
  output$scenarios_plot <- renderPlot({
    x <- d$scenarios
    x$scenario <- factor(paste(x$scenario, x$description, sep = ": "), levels = rev(paste(x$scenario,x$description,sep = ": ")))
    rd <- input$scenario_measure == "RD"
    x$value <- if (rd) x$rd_pp else x$rr
    ggplot(x, aes(value, scenario)) +
      geom_vline(xintercept = if (rd) 0 else 1, linetype = 2, color = "#8B929A") +
      geom_point(color = "#793A62", size = 4) + expand_limits(x = if (rd) 0 else 1) +
      labs(x = if (rd) "Crude risk difference (pp)" else "Crude risk ratio", y = NULL) + chart_theme()
  }, res = 110)
  output$scenarios <- tbl(data.frame(Scenario = paste(d$scenarios$scenario,d$scenarios$description,sep = ": "),
       "Placebo events/N" = paste(d$scenarios$placebo_events,d$scenarios$n_per_arm,sep="/"),
       "Methylcobalamin events/N" = paste(d$scenarios$methyl_events,d$scenarios$n_per_arm,sep="/"),
       "RD (pp)" = fmt(d$scenarios$rd_pp), RR = fmt(d$scenarios$rr,3), check.names = FALSE))
  hfs_grade <- subset(d$hfs, section == "Final HFS grade")
  hfs_mod <- subset(d$hfs, section == "HFS-related capecitabine modification")
  arm_table <- function(x, digits = 1) {
    p <- subset(x, arm == "Placebo"); m <- subset(x, arm == "Methylcobalamin")
    stopifnot(identical(p$category,m$category))
    data.frame(Category = p$category, Placebo = paste0(p$n," (",fmt(p$percent,digits),"%)"),
               Methylcobalamin = paste0(m$n," (",fmt(m$percent,digits),"%)"))
  }
  output$hfs_grade <- renderPlot({
    x <- hfs_grade; x$value <- x$percent; bar_compare(x, upper = 60)
  }, res = 110)
  output$hfs_mod <- renderPlot({
    x <- subset(hfs_mod, category %in% c("25% dose reduction","50% dose reduction","Discontinuation"))
    x$value <- x$percent; bar_compare(x, upper = 15)
  }, res = 110)
  output$hfs_grade_table <- tbl(arm_table(hfs_grade))
  output$hfs_mod_table <- tbl(arm_table(hfs_mod))
  cycle_data <- reactive(subset(d$cycles, grade == input$cycle_grade))
  output$cycle_plot <- renderPlot({
    x <- cycle_data(); x$arm <- nice_arm(x$arm)
    ggplot(x, aes(factor(cycle), n, fill = arm)) + geom_col(position = "dodge", width = .7) +
      cols() + labs(x = "Capecitabine cycle", y = "Recorded count") + chart_theme()
  }, res = 110)
  output$cycle_table <- renderTable({
    x <- cycle_data()
    data.frame(Cycle = 1:8, Placebo = subset(x,arm == "Placebo")$n,
               Methylcobalamin = subset(x,arm == "Methylcobalamin")$n)
  }, striped = TRUE)
  output$onset <- tbl(table_names(d$onset,c("Statistic","Placebo","Methylcobalamin")))
  output$qol_adjusted <- renderPlot({
    x <- d$qol_adjusted; x$visit <- factor(x$visit, levels = visits); x$arm <- nice_arm(x$arm)
    ggplot(x, aes(visit, mean, color = arm, group = arm)) +
      geom_line(linewidth = 1) + geom_point(size = 3) + geom_errorbar(aes(ymin=lower,ymax=upper),width=.08) +
      lines() + expand_limits(y=0) + labs(x=NULL,y="Adjusted HF-QoL score") + chart_theme()
  }, res=110)
  output$qol_adj_table <- tbl(data.frame(Visit=d$qol_adjusted$visit, Arm=d$qol_adjusted$arm,
       "Adjusted mean (95% CI)"=with(d$qol_adjusted,ci(mean,lower,upper)), check.names=FALSE))
  output$qol_diff <- renderPlot({
    x <- d$qol_contrasts; x$visit <- factor(x$visit, levels = rev(visits[-1]))
    ggplot(x,aes(estimate,visit)) + geom_vline(xintercept=0,linetype=2,color="#8B929A") +
      geom_segment(aes(x=lower,xend=upper,yend=visit),linewidth=1.1,color="#793A62") +
      geom_point(size=4,color="#793A62") + labs(x="Adjusted mean difference",y=NULL) + chart_theme()
  }, res=110)
  output$qol_diff_table <- tbl(data.frame(Visit=d$qol_contrasts$visit,
       "Difference (95% CI)"=with(d$qol_contrasts,ci(estimate,lower,upper)),
       "Nominal p"=fmt(d$qol_contrasts$p_value,4),check.names=FALSE))
  output$qol_tests <- tbl(data.frame(Test=d$qol_tests$test,"Nominal p"=fmt(d$qol_tests$p_value,4),check.names=FALSE))
  observed_qol <- reactive(subset(d$qol_observed, instrument == input$instrument))
  output$qol_observed <- renderPlot({
    x <- observed_qol(); x$visit <- factor(x$visit,levels=visits); x$arm <- nice_arm(x$arm)
    ggplot(x,aes(visit,mean,color=arm,group=arm)) + geom_line(linewidth=1) + geom_point(size=3) +
      lines() + expand_limits(y=0) + labs(x=NULL,y="Observed mean score") + chart_theme()
  }, res=110)
  output$qol_obs_table <- renderTable({
    x <- observed_qol()
    data.frame(Visit=x$visit,Arm=x$arm,"Mean (SD)"=paste0(fmt(x$mean)," (",fmt(x$sd),")"),check.names=FALSE)
  },striped=TRUE)
  output$surv_figure <- renderUI({
    id <- if (input$surv_endpoint == "Disease-free survival (DFS)") "F14.2.2" else "F14.2.3"
    tagList(figure_view(id,paste("Original SAS Kaplan–Meier plot:",input$surv_endpoint)),source_link(id))
  })
  surv_data <- reactive(subset(d$survival, endpoint == input$surv_endpoint))
  surv_counts <- reactive(subset(d$survival_counts, endpoint == input$surv_endpoint))
  output$surv_events <- renderTable({
    x <- surv_counts()
    p <- subset(x,arm=="Placebo"); m <- subset(x,arm=="Methylcobalamin")
    table_names(data.frame(p$statistic,p$n,m$n),c("Statistic","Placebo","Methylcobalamin"))
  },striped=TRUE)
  output$surv_milestones <- renderPlot({
    x <- surv_data(); x$arm <- nice_arm(x$arm)
    pd <- position_dodge(width=.28)
    ggplot(x,aes(factor(year),estimate,color=arm,group=arm)) +
      geom_errorbar(aes(ymin=lower,ymax=upper),width=.08,position=pd) +
      geom_point(size=3,position=pd) + lines() +
      scale_y_continuous(limits=c(0,100),breaks=seq(0,100,20)) +
      labs(x="Years since randomization",y="Survival (%)") + chart_theme()
  },res=110)
  output$surv_table <- renderTable({
    x <- surv_data()
    data.frame(Year=x$year,Arm=x$arm,"Survival % (95% CI)"=ci(x$estimate,x$lower,x$upper),check.names=FALSE)
  },striped=TRUE)
  safety_data <- reactive(subset(d$safety_category,threshold==input$threshold))
  output$safety_plot <- renderPlot({
    x <- safety_data(); x$value <- x$percent
    order_cat <- names(sort(tapply(x$value,x$category,max),decreasing=TRUE))
    x <- x[order(match(x$category,order_cat)),]
    bar_compare(x,upper=if(input$threshold=="Grade 3+") 20 else 55)
  },res=110)
  output$safety_counts <- renderTable(arm_table(safety_data(), digits = 2),striped=TRUE)
  severity_data <- reactive(subset(d$safety_severity, category==input$toxicity))
  output$severity <- renderPlot({
    x <- severity_data(); x$arm <- nice_arm(x$arm); x$grade <- factor(x$grade,levels=0:4)
    ggplot(x,aes(arm,n/117*100,fill=grade)) + geom_col(width=.6) + coord_flip(ylim=c(0,100)) +
      scale_fill_manual(values=grade_colors,breaks=as.character(0:4),drop=FALSE) +
      scale_y_continuous(breaks=seq(0,100,25),expand=expansion(mult=c(0,.01))) +
      labs(x=NULL,y="Participants (%)",fill="Grade") + chart_theme() + theme(legend.title=element_text())
  },res=110)
  output$severity_table <- renderTable({
    x <- severity_data(); p <- subset(x,arm=="Placebo"); m <- subset(x,arm=="Methylcobalamin")
    data.frame(Grade=p$grade,Placebo=paste0(p$n," (",fmt(p$percent),"%)"),
               Methylcobalamin=paste0(m$n," (",fmt(m$percent),"%)"))
  },striped=TRUE)
  output$archive <- renderUI({
    x <- d$manifest
    if (input$archive_section!="All") x <- subset(x,section==input$archive_section)
    tagList(lapply(seq_len(nrow(x)), function(i) {
      div(class="archive-row",div(span(class="archive-id",x$id[i]),strong(x$title[i])),
          tags$a(class="btn btn-default",href=paste0("tlf/",x$file[i]),target="_blank",rel="noopener","Open PDF"),
          tags$a(class="btn btn-default",href=paste0("tlf/",x$file[i]),download=x$file[i],"Download"))
    }))
  })
}
shinyApp(ui, server)
