namespace Origo.Bifrost.ServiceManagement;

using Microsoft.Service.Setup;
using Origo.Bifrost;

/// <summary>
/// Reports the Service Management setup state to Help.Apps.Get (#59). Read-only: it reads one Service Mgt. Setup
/// record with SetLoadFields, writes nothing, calls nothing outside and reports no licence or trial state.
/// This app has no setup table of its own; its message types need the number series in Service Mgt. Setup.
/// Steps, in the order a person does them: the Service Mgt. Setup record, the document number series
/// (orders, quotes, invoices, credit memos), the posted document number series and the contract number series.
/// The app is ready when all four are done. A caller that cannot read Service Mgt. Setup sees nothing done.
/// </summary>
codeunit 10076176 "Svc App Status ori"
{
    Access = Internal;
    InherentPermissions = X;
    InherentEntitlements = X;

    var
        SetupCodeTok: Label 'SERVICESETUP', Locked = true;
        DocumentCodeTok: Label 'DOCUMENTNOS', Locked = true;
        PostingCodeTok: Label 'POSTINGNOS', Locked = true;
        ContractCodeTok: Label 'CONTRACTNOS', Locked = true;
        ResourceSuggestTok: Label 'Service.Resource.Suggest', Locked = true;
        SetupNameLbl: Label 'Service Mgt. Setup', Comment = 'is-IS=Uppsetning þjónustukerfis';
        DocumentNameLbl: Label 'Service document number series', Comment = 'is-IS=Númeraraðir þjónustuskjala';
        PostingNameLbl: Label 'Posted service document number series', Comment = 'is-IS=Númeraraðir bókaðra þjónustuskjala';
        ContractNameLbl: Label 'Service contract number series', Comment = 'is-IS=Númeraraðir þjónustusamninga';
        SetupActionLbl: Label 'Open Service Mgt. Setup and fill in the Numbering tab.', Comment = 'is-IS=Opnaðu Uppsetning þjónustukerfis og fylltu út flipann Númeraröð.';
        DocumentActionLbl: Label 'In Service Mgt. Setup, fill in Service Order Nos., Service Quote Nos., Service Invoice Nos. and Service Credit Memo Nos.', Comment = 'is-IS=Fylltu út Service Order Nos., Service Quote Nos., Service Invoice Nos. og Service Credit Memo Nos. í Service Mgt. Setup.';
        PostingActionLbl: Label 'In Service Mgt. Setup, fill in Posted Service Shipment Nos., Posted Service Invoice Nos. and Posted Serv. Credit Memo Nos.', Comment = 'is-IS=Fylltu út Posted Service Shipment Nos., Posted Service Invoice Nos. og Posted Serv. Credit Memo Nos. í Service Mgt. Setup.';
        ContractActionLbl: Label 'In Service Mgt. Setup, fill in Service Contract Nos., Contract Invoice Nos. and Contract Credit Memo Nos.', Comment = 'is-IS=Fylltu út Service Contract Nos., Contract Invoice Nos. og Contract Credit Memo Nos. í Service Mgt. Setup.';
        ReadyActionLbl: Label 'Find the best resource for a service item line with Service.Resource.Suggest.', Comment = 'is-IS=Finndu besta forðann fyrir línu þjónustuhlutar með Service.Resource.Suggest.';
        WriteNoteLbl: Label 'The message types that change service documents need the Bifrost Service Management permission set; read-only users can run the read types.', Comment = 'is-IS=Skilaboðagerðir sem breyta þjónustuskjölum þurfa heimildasettið Bifröst - þjónustustjórnun; notendur með lesaðgang geta keyrt lestrargerðirnar.';
        FaultLevelNoteLbl: Label 'Service.FaultResolution.Suggest needs a Fault Reporting Level other than None in Service Mgt. Setup.', Comment = 'is-IS=Service.FaultResolution.Suggest þarf annað Fault Reporting Level en None í Service Mgt. Setup.';

    /// <summary>True when AppId is this app's own id (from the current module, no GUID literal).</summary>
    procedure IsOwnApp(AppId: Guid): Boolean
    var
        Info: ModuleInfo;
    begin
        NavApp.GetCurrentModuleInfo(Info);
        exit(AppId = Info.Id());
    end;

    /// <summary>
    /// Fills Foundation's builder. The overview (Detail = false) gets the ready state and the next step;
    /// the detail also gets every step with its action and the notes.
    /// </summary>
    procedure AddStatus(Detail: Boolean; var AppStatus: Codeunit "Help App Status ori")
    var
        Setup: Record "Service Mgt. Setup";
        HasSetup: Boolean;
        HasDocumentNos: Boolean;
        HasPostingNos: Boolean;
        HasContractNos: Boolean;
    begin
        HasSetup := ReadSetup(Setup);
        if HasSetup then begin
            HasDocumentNos := (Setup."Service Order Nos." <> '') and (Setup."Service Quote Nos." <> '') and
                (Setup."Service Invoice Nos." <> '') and (Setup."Service Credit Memo Nos." <> '');
            HasPostingNos := (Setup."Posted Service Shipment Nos." <> '') and (Setup."Posted Service Invoice Nos." <> '') and
                (Setup."Posted Serv. Credit Memo Nos." <> '');
            HasContractNos := (Setup."Service Contract Nos." <> '') and (Setup."Contract Invoice Nos." <> '') and
                (Setup."Contract Credit Memo Nos." <> '');
        end;
        AppStatus.SetReady(HasSetup and HasDocumentNos and HasPostingNos and HasContractNos);
        case true of
            not HasSetup:
                AppStatus.SetNextStep(SetupActionLbl, '', Page::"Service Mgt. Setup");
            not HasDocumentNos:
                AppStatus.SetNextStep(DocumentActionLbl, '', Page::"Service Mgt. Setup");
            not HasPostingNos:
                AppStatus.SetNextStep(PostingActionLbl, '', Page::"Service Mgt. Setup");
            not HasContractNos:
                AppStatus.SetNextStep(ContractActionLbl, '', Page::"Service Mgt. Setup");
            else
                AppStatus.SetNextStep(ReadyActionLbl, ResourceSuggestTok, 0);
        end;
        if not Detail then
            exit;
        AppStatus.AddStep(SetupCodeTok, SetupNameLbl, HasSetup);
        AppStatus.SetStepAction(SetupCodeTok, '', Page::"Service Mgt. Setup", SetupActionLbl);
        AppStatus.AddStep(DocumentCodeTok, DocumentNameLbl, HasDocumentNos);
        AppStatus.SetStepAction(DocumentCodeTok, '', Page::"Service Mgt. Setup", DocumentActionLbl);
        AppStatus.AddStep(PostingCodeTok, PostingNameLbl, HasPostingNos);
        AppStatus.SetStepAction(PostingCodeTok, '', Page::"Service Mgt. Setup", PostingActionLbl);
        AppStatus.AddStep(ContractCodeTok, ContractNameLbl, HasContractNos);
        AppStatus.SetStepAction(ContractCodeTok, '', Page::"Service Mgt. Setup", ContractActionLbl);
        AppStatus.AddNote(WriteNoteLbl);
        if HasSetup and (Setup."Fault Reporting Level" = Setup."Fault Reporting Level"::None) then
            AppStatus.AddNote(FaultLevelNoteLbl);
    end;

    local procedure ReadSetup(var Setup: Record "Service Mgt. Setup"): Boolean
    begin
        if not Setup.ReadPermission() then
            exit(false);
        Setup.ReadIsolation := IsolationLevel::ReadCommitted;
        Setup.SetLoadFields("Service Order Nos.", "Service Quote Nos.", "Service Invoice Nos.", "Service Credit Memo Nos.",
            "Posted Service Shipment Nos.", "Posted Service Invoice Nos.", "Posted Serv. Credit Memo Nos.",
            "Service Contract Nos.", "Contract Invoice Nos.", "Contract Credit Memo Nos.", "Fault Reporting Level");
        exit(Setup.Get());
    end;
}
