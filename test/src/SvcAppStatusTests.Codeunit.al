namespace Origo.Bifrost.ServiceManagement.Test;

using Microsoft.Service.Setup;
using Origo.Bifrost;
using Origo.Bifrost.ServiceManagement;
using System.TestLibraries.Utilities;

/// <summary>
/// Bifrost Service Management reports its own setup state to Help.Apps.Get (#59). Every scenario goes through
/// the Dispatcher in 1033 and 1039. The tests change only Service Mgt. Setup; the test runner rolls every change back.
/// The app catalogue cannot be read in tests, so Help.Apps.Get uses its installed-apps fallback, which asks
/// the app the same way.
/// </summary>
codeunit 97796 "Svc App Status Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        AppNameTok: Label 'Bifrost Service Management', Locked = true;
        FoundationNameTok: Label 'Bifrost Foundation', Locked = true;
        SeriesTok: Label 'SVC97796', Locked = true;
        ResourceSuggestTok: Label 'Service.Resource.Suggest', Locked = true;
        SetupActionEnTxt: Label 'Open Service Mgt. Setup and fill in the Numbering tab.', Locked = true;
        SetupActionIsTxt: Label 'Opnaðu Uppsetning þjónustukerfis og fylltu út flipann Númeraröð.', Locked = true;
        PostingActionEnTxt: Label 'In Service Mgt. Setup, fill in Posted Service Shipment Nos., Posted Service Invoice Nos. and Posted Serv. Credit Memo Nos.', Locked = true;
        PostingActionIsTxt: Label 'Fylltu út Posted Service Shipment Nos., Posted Service Invoice Nos. og Posted Serv. Credit Memo Nos. í Service Mgt. Setup.', Locked = true;
        ReadyActionEnTxt: Label 'Find the best resource for a service item line with Service.Resource.Suggest.', Locked = true;
        ReadyActionIsTxt: Label 'Finndu besta forðann fyrir línu þjónustuhlutar með Service.Resource.Suggest.', Locked = true;
        FaultNoteEnTxt: Label 'Service.FaultResolution.Suggest needs a Fault Reporting Level other than None in Service Mgt. Setup.', Locked = true;

    [Test]
    procedure AC06_NotSetUp_OverviewAndDetail_1033()
    begin
        NotSetUp(1033, SetupActionEnTxt);
    end;

    [Test]
    procedure AC06_NotSetUp_OverviewAndDetail_1039()
    begin
        NotSetUp(1039, SetupActionIsTxt);
    end;

    [Test]
    procedure AC06_FullySetUp_IsReady_1033()
    begin
        FullySetUp(1033, ReadyActionEnTxt);
    end;

    [Test]
    procedure AC06_FullySetUp_IsReady_1039()
    begin
        FullySetUp(1039, ReadyActionIsTxt);
    end;

    [Test]
    procedure AC04_PartlySetUp_NextStepIsFirstOpenStep_1033()
    begin
        PartlySetUp(1033, PostingActionEnTxt);
    end;

    [Test]
    procedure AC04_PartlySetUp_NextStepIsFirstOpenStep_1039()
    begin
        PartlySetUp(1039, PostingActionIsTxt);
    end;

    [Test]
    procedure AC04_FaultLevelNone_AddsNote()
    var
        Entry: JsonObject;
        Token: JsonToken;
        Note: JsonToken;
        Found: Boolean;
    begin
        // [GIVEN] every number series filled, fault reporting turned off
        SetSetup(true, true, true, true);
        SetFaultLevel(true);
        // [WHEN] the detail is read
        Entry := ResultOf(Dispatch(AppNameTok, 1033));
        // [THEN] the app is still ready and a second note names the fault reporting level
        Entry.Get('ready', Token);
        Assert.IsTrue(Token.AsValue().AsBoolean(), 'The fault reporting level does not block readiness.');
        Entry.Get('notes', Token);
        Assert.AreEqual(2, Token.AsArray().Count(), 'Two notes when fault reporting is off.');
        foreach Note in Token.AsArray() do
            if Note.AsValue().AsText() = FaultNoteEnTxt then
                Found := true;
        Assert.IsTrue(Found, 'The fault reporting note is in the detail.');
    end;

    [Test]
    procedure AC01_OtherAppIdIsIgnored()
    var
        SvcAppStatus: Codeunit "Svc App Status ori";
        Entry: JsonObject;
        EntryText: Text;
        Info: ModuleInfo;
    begin
        // [GIVEN] Service Management not set up
        DeleteSetup();
        // [THEN] another app id is not this app's own id; this app's id is
        Assert.IsFalse(SvcAppStatus.IsOwnApp(CreateGuid()), 'Another app id is ignored.');
        NavApp.GetModuleInfo('f74e6852-7965-4c14-afb7-1102e080cda7', Info);
        Assert.IsTrue(SvcAppStatus.IsOwnApp(Info.Id()), 'The own app id is answered.');
        // [WHEN] the Foundation detail is read
        Entry := ResultOf(Dispatch(FoundationNameTok, 1033));
        Entry.WriteTo(EntryText);
        // [THEN] none of this app's steps or texts reach the Foundation entry
        Assert.IsFalse(EntryText.Contains('SERVICESETUP'), 'No Service Management step on Foundation: ' + EntryText);
        Assert.IsFalse(EntryText.Contains(SetupActionEnTxt), 'No Service Management next step on Foundation.');
    end;

    local procedure NotSetUp(LanguageId: Integer; ExpectedNextStep: Text)
    var
        Entry: JsonObject;
        Token: JsonToken;
        Step: JsonToken;
        Codes: Text;
    begin
        // [GIVEN] no Service Mgt. Setup record
        DeleteSetup();
        // [WHEN] the overview is read
        Entry := FindEntry(Dispatch('', LanguageId), 'setupNotFinished', AppNameTok);
        // [THEN] the app is not ready, it answered itself and names the setup page as the next step
        Assert.AreEqual('app', TextOf(Entry, 'statusSource'), 'The app answers for itself.');
        Assert.AreEqual(ExpectedNextStep, TextOf(Entry, 'nextStep'), 'Next step text in the session language.');
        Assert.AreNotEqual('', TextOf(Entry, 'nextPageUrl'), 'The next step links Service Mgt. Setup.');
        Assert.IsFalse(Entry.Contains('setupSteps'), 'The overview has no steps.');
        Assert.IsFalse(Entry.Contains('notes'), 'The overview has no notes.');
        // [WHEN] the detail is read
        Entry := ResultOf(Dispatch(AppNameTok, LanguageId));
        // [THEN] four steps in order, none completed, and one note
        Assert.AreEqual('app', TextOf(Entry, 'statusSource'), 'Detail: the app answers for itself.');
        Entry.Get('ready', Token);
        Assert.IsFalse(Token.AsValue().AsBoolean(), 'Not ready.');
        Entry.Get('setupSteps', Token);
        foreach Step in Token.AsArray() do begin
            Codes += TextOf(Step.AsObject(), 'code') + ',';
            Step.AsObject().Get('completed', Token);
            Assert.IsFalse(Token.AsValue().AsBoolean(), 'No step is done: ' + TextOf(Step.AsObject(), 'code'));
            Assert.AreNotEqual('', TextOf(Step.AsObject(), 'text'), 'Each step says what to do.');
            if TextOf(Step.AsObject(), 'code') = 'SERVICESETUP' then
                Assert.AreEqual(ExpectedNextStep, TextOf(Step.AsObject(), 'text'), 'The setup step names the page and tab in the session language.');
            Assert.AreNotEqual('', TextOf(Step.AsObject(), 'pageUrl'), 'Each step links its setup page.');
        end;
        Assert.AreEqual('SERVICESETUP,DOCUMENTNOS,POSTINGNOS,CONTRACTNOS,', Codes, 'Steps in the order a person does them.');
        Entry.Get('notes', Token);
        Assert.AreEqual(1, Token.AsArray().Count(), 'One note in the detail.');
    end;

    local procedure PartlySetUp(LanguageId: Integer; ExpectedNextStep: Text)
    var
        Entry: JsonObject;
        Token: JsonToken;
        Step: JsonToken;
        Done: Text;
    begin
        // [GIVEN] setup with document and contract series, but no posted document series
        SetSetup(true, false, true, false);
        // [WHEN] the overview is read
        Entry := FindEntry(Dispatch('', LanguageId), 'setupNotFinished', AppNameTok);
        // [THEN] the next step is the posted document series step
        Assert.AreEqual('app', TextOf(Entry, 'statusSource'), 'The app answers for itself.');
        Assert.AreEqual(ExpectedNextStep, TextOf(Entry, 'nextStep'), 'The first open step is the next step.');
        // [WHEN] the detail is read
        Entry := ResultOf(Dispatch(AppNameTok, LanguageId));
        // [THEN] exactly the setup, document and contract steps are done
        Entry.Get('setupSteps', Token);
        foreach Step in Token.AsArray() do begin
            Step.AsObject().Get('completed', Token);
            if Token.AsValue().AsBoolean() then
                Done += TextOf(Step.AsObject(), 'code') + ',';
        end;
        Assert.AreEqual('SERVICESETUP,DOCUMENTNOS,CONTRACTNOS,', Done, 'Completed comes from the data.');
    end;

    local procedure FullySetUp(LanguageId: Integer; ExpectedNextStep: Text)
    var
        Entry: JsonObject;
        Token: JsonToken;
        Step: JsonToken;
    begin
        // [GIVEN] every setup step done, fault reporting on
        SetSetup(true, true, true, false);
        // [WHEN] the overview is read
        Entry := FindEntry(Dispatch('', LanguageId), 'ready', AppNameTok);
        // [THEN] the app is ready and points a caller to a read type
        Assert.AreEqual('app', TextOf(Entry, 'statusSource'), 'The app answers for itself.');
        Assert.AreEqual(ResourceSuggestTok, TextOf(Entry, 'nextMessageType'), 'Ready: the next type is a read type.');
        // [WHEN] the detail is read
        Entry := ResultOf(Dispatch(AppNameTok, LanguageId));
        // [THEN] ready, every step completed, one note
        Entry.Get('ready', Token);
        Assert.IsTrue(Token.AsValue().AsBoolean(), 'Ready.');
        Assert.AreEqual(ExpectedNextStep, TextOf(Entry, 'nextStep'), 'Ready next step text in the session language.');
        Entry.Get('setupSteps', Token);
        Assert.AreEqual(4, Token.AsArray().Count(), 'Four steps.');
        foreach Step in Token.AsArray() do begin
            Step.AsObject().Get('completed', Token);
            Assert.IsTrue(Token.AsValue().AsBoolean(), 'Step done: ' + TextOf(Step.AsObject(), 'code'));
        end;
        Entry.Get('notes', Token);
        Assert.AreEqual(1, Token.AsArray().Count(), 'One note when fault reporting is on.');
    end;

    local procedure Dispatch(Subject: Text; LanguageId: Integer) Response: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        ResponseText: Text;
        ResponseContentType: Text[100];
        MessageId: Guid;
        TaskId: Guid;
        ResponseTime: Duration;
    begin
        RequestContent.AddText('{}');
        Dispatcher.EnqueueAndProcess(Enum::"Message Type ori"::"Help.Apps.Get", Enum::"Message Version ori"::"1.0", CopyStr(Subject, 1, 250), 'servicemanagement59-tests', 'application/json', RequestContent, TaskId, LanguageId, MessageId, ResponseContent, ResponseContentType, ResponseTime);
        ResponseContent.GetSubText(ResponseText, 1);
        Response.ReadFrom(ResponseText);
    end;

    local procedure ResultOf(Response: JsonObject): JsonObject
    var
        Token: JsonToken;
    begin
        if not Response.Get('result', Token) then
            Error(Format(Response));
        exit(Token.AsObject());
    end;

    local procedure FindEntry(Response: JsonObject; Bucket: Text; Name: Text): JsonObject
    var
        Token: JsonToken;
        Entry: JsonToken;
    begin
        if not ResultOf(Response).Get(Bucket, Token) then
            Error('%1 is missing: %2', Bucket, Format(Response));
        foreach Entry in Token.AsArray() do
            if TextOf(Entry.AsObject(), 'name') = Name then
                exit(Entry.AsObject());
        Error('%1 is not in %2: %3', Name, Bucket, Format(Response));
    end;

    local procedure TextOf(Object: JsonObject; Name: Text): Text
    var
        Token: JsonToken;
    begin
        if Object.Get(Name, Token) then
            if Token.IsValue() then
                if not Token.AsValue().IsNull() then
                    exit(Token.AsValue().AsText());
        exit('');
    end;

    local procedure DeleteSetup()
    var
        Setup: Record "Service Mgt. Setup";
    begin
        Setup.DeleteAll(false);
    end;

    local procedure SetSetup(DocumentNos: Boolean; PostingNos: Boolean; ContractNos: Boolean; KeepFaultLevel: Boolean)
    var
        Setup: Record "Service Mgt. Setup";
    begin
        DeleteSetup();
        Setup.Init();
        Setup."Service Order Nos." := SeriesOrBlank(DocumentNos);
        Setup."Service Quote Nos." := SeriesOrBlank(DocumentNos);
        Setup."Service Invoice Nos." := SeriesOrBlank(DocumentNos);
        Setup."Service Credit Memo Nos." := SeriesOrBlank(DocumentNos);
        Setup."Posted Service Shipment Nos." := SeriesOrBlank(PostingNos);
        Setup."Posted Service Invoice Nos." := SeriesOrBlank(PostingNos);
        Setup."Posted Serv. Credit Memo Nos." := SeriesOrBlank(PostingNos);
        Setup."Service Contract Nos." := SeriesOrBlank(ContractNos);
        Setup."Contract Invoice Nos." := SeriesOrBlank(ContractNos);
        Setup."Contract Credit Memo Nos." := SeriesOrBlank(ContractNos);
        if not KeepFaultLevel then
            Setup."Fault Reporting Level" := Setup."Fault Reporting Level"::Fault;
        Setup.Insert(false);
    end;

    local procedure SetFaultLevel(TurnOff: Boolean)
    var
        Setup: Record "Service Mgt. Setup";
    begin
        Setup.Get();
        if TurnOff then
            Setup."Fault Reporting Level" := Setup."Fault Reporting Level"::None
        else
            Setup."Fault Reporting Level" := Setup."Fault Reporting Level"::Fault;
        Setup.Modify(false);
    end;

    local procedure SeriesOrBlank(Filled: Boolean): Code[20]
    begin
        if Filled then
            exit(SeriesTok);
        exit('');
    end;
}
