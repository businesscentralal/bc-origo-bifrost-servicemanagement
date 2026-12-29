namespace Origo.Bifrost.ServiceManagement;

using Microsoft.Projects.Resources.Resource;
using Microsoft.Service.Document;
using Origo.Bifrost;

/// <summary>
/// Keeps allocation status and resource identity on Service.Allocation.Allocate, except while setup mode is active for the
/// calling, approved session source: then Data.Records.Set writes them within Business Central's own checks.
/// </summary>
codeunit 10076064 "Svc Alloc Restrict ori"
{
    Access = Internal;
    InherentPermissions = X;
    InherentEntitlements = X;

    [EventSubscriber(ObjectType::Table, Database::"Message Argument ori", OnAfterIsFieldWriteRestrictedForDataRecords, '', false, false)]
    local procedure RestrictAllocationFields(TableNo: Integer; FieldNo: Integer; Force: Boolean; var IsRestricted: Boolean)
    begin
        if (TableNo = Database::"Service Order Allocation") and IsGuardedField(FieldNo) then
            if not SetupMode.IsActive() then
                IsRestricted := true;
    end;

    /// <summary>
    /// Data.Records.Set assigns a value before it validates it, so Business Central's Resource Group No. trigger sees no change.
    /// In setup mode this gives xRec the previous group: the stored one, or that of the resource the same request sets.
    /// </summary>
    [EventSubscriber(ObjectType::Table, Database::"Service Order Allocation", OnBeforeValidateEvent, "Resource Group No.", false, false)]
    local procedure CorrectPreviousResourceGroup(var Rec: Record "Service Order Allocation"; var xRec: Record "Service Order Allocation"; CurrFieldNo: Integer)
    var
        Stored: Record "Service Order Allocation";
        Resource: Record Resource;
    begin
        if Rec.IsTemporary() then
            exit;
        if xRec."Resource Group No." <> Rec."Resource Group No." then
            exit;
        if Rec.GetHideDialog() then
            exit;
        if not SetupMode.IsActive() then
            exit;
        Stored.SetLoadFields("Resource No.", "Resource Group No.");
        if not Stored.Get(Rec."Entry No.") then
            exit;
        xRec."Resource Group No." := Stored."Resource Group No.";
        if (Stored."Resource No." = Rec."Resource No.") or (Rec."Resource No." = '') then
            exit;
        Resource.SetLoadFields("Resource Group No.");
        if Resource.Get(Rec."Resource No.") then
            xRec."Resource Group No." := Resource."Resource Group No.";
    end;

    /// <summary>
    /// Business Central opens a reason page before it reallocates, which an API call cannot answer. In setup mode the change
    /// is refused here with the message type that does it.
    /// </summary>
    [EventSubscriber(ObjectType::Table, Database::"Service Order Allocation", OnBeforeCreateReallocationEntry, '', false, false)]
    local procedure RefuseReallocation(var ServiceOrderAllocation: Record "Service Order Allocation"; var IsHandled: Boolean)
    var
        ReallocationErr: Label 'This allocation is already active or needs reallocation, so Data.Records.Set cannot give it another resource or resource group. Use Service.Allocation.Allocate.', Comment = 'is-IS=Þessi úthlutun er þegar virk eða þarfnast endurúthlutunar og því getur Data.Records.Set ekki sett annan forða eða forðaflokk á hana. Notaðu Service.Allocation.Allocate.';
    begin
        if ServiceOrderAllocation.IsTemporary() then
            exit;
        if ServiceOrderAllocation.GetHideDialog() then
            exit;
        if not SetupMode.IsActive() then
            exit;
        Error(ReallocationErr);
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Bifrost Setup Mode ori", OnCollectSetupModeScope, '', false, false)]
    local procedure AddSetupModeScope(var ScopeText: TextBuilder)
    var
        ScopeLbl: Label 'Service management: setup mode also lets Data.Records.Set write Status, Resource No. and Resource Group No. on Service Order Allocation and Loaner No. on Service Item Line (which lends the loaner as Business Central does), within Business Central checks and permissions. A new allocation cannot be inserted: Business Central creates it with the service item line, and you update that row. Another resource or resource group on an Active or Reallocation Needed allocation is refused: use Service.Allocation.Allocate. Still closed: Change Status on Service Contract Header, Release Status on Service Header, the posted quantities on Service Line and the posting marker of this app.', Comment = 'is-IS=Þjónustukerfið: uppsetningarhamur leyfir Data.Records.Set einnig að skrifa Status, Resource No. og Resource Group No. í töflunni Service Order Allocation og Loaner No. í töflunni Service Item Line (sem lánar lánstækið eins og Business Central gerir), innan athugana og heimilda Business Central. Ekki er hægt að stofna nýja úthlutun: Business Central stofnar hana með þjónustuvörulínunni og þú uppfærir þá færslu. Öðrum forða eða forðaflokki er hafnað á úthlutun sem er virk eða þarfnast endurúthlutunar: notaðu Service.Allocation.Allocate. Áfram lokað: Change Status í töflunni Service Contract Header, Release Status í töflunni Service Header, bókað magn í töflunni Service Line og bókunarmerki þessa kerfis.';
    begin
        ScopeText.AppendLine(ScopeLbl);
    end;

    [EventSubscriber(ObjectType::Table, Database::"Message Argument ori", OnGetDedicatedMessageTypeHintForField, '', false, false)]
    local procedure AllocationFieldHint(TableNo: Integer; FieldNo: Integer; var Hint: Text)
    var
        HintLbl: Label 'Use Service.Allocation.Allocate', Comment = 'is-IS=Notaðu Service.Allocation.Allocate';
    begin
        if (TableNo = Database::"Service Order Allocation") and IsGuardedField(FieldNo) then
            Hint := HintLbl;
    end;

    local procedure IsGuardedField(FieldNo: Integer): Boolean
    var
        Alloc: Record "Service Order Allocation";
    begin
        if FieldNo = Alloc.FieldNo(Status) then
            exit(true);
        if FieldNo = Alloc.FieldNo("Resource No.") then
            exit(true);
        if FieldNo = Alloc.FieldNo("Resource Group No.") then
            exit(true);
        exit(false);
    end;

    var
        SetupMode: Codeunit "Bifrost Setup Mode ori";
}
