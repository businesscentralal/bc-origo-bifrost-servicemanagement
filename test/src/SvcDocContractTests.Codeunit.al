namespace Origo.Bifrost.ServiceManagement.Test;

using Origo.Bifrost;
using System.TestLibraries.Utilities;

/// <summary>Checks the help chapters of standalone billing types and their bilingual catalogue texts.</summary>
codeunit 97759 "Svc Doc Contract Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;
    RequiredTestIsolation = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Data: Codeunit "Svc Test Data ori";

    [Test]
    procedure Scenario_AC06_AllHelp_EnglishAndIcelandic()
    var
        TypeName: Text;
    begin
        // Story #22 AC06 | Time: none | Risk: help stays English, discovery is translated.
        foreach TypeName in 'Service.Document.Post|Service.Document.PreviewPost|Service.Invoice.GetShipmentLines'.Split('|') do begin
            CheckContract(TypeName, 1033);
            CheckContract(TypeName, 1039);
        end;
        CheckCatalogue("Message Type ori"::"Service.Document.Post", 'post service invoice', 'bóka þjónustureikning');
        CheckCatalogue("Message Type ori"::"Service.Document.PreviewPost", 'preview service invoice', 'forskoða þjónustureikning');
        CheckCatalogue("Message Type ori"::"Service.Invoice.GetShipmentLines", 'get service shipments', 'sækja þjónustuafhendingar');
    end;

    [Test]
    procedure Scenario_AC04_DocPreview_Catalogue_Outbound()
    begin
        // Story #58 AC04 | Time: none | Risk: catalogue direction drifts from Outbound.
        Assert.AreEqual('Outbound', Data.TextValue(Data.HelpRow(true, 'Service.Document.PreviewPost', 1033), 'messageDirection'), 'Catalogue direction 1033.');
        Assert.AreEqual('Outbound', Data.TextValue(Data.HelpRow(true, 'Service.Document.PreviewPost', 1039), 'messageDirection'), 'Catalogue direction 1039.');
    end;

    [Test]
    procedure Scenario_AC05_DocPreview_Contract_Outbound()
    begin
        // Story #58 AC05 | Time: none | Risk: contract direction drifts from Outbound.
        Assert.AreEqual('Outbound', Data.TextValue(Data.HelpRow(false, 'Service.Document.PreviewPost', 1033), 'messageDirection'), 'Contract direction 1033.');
        Assert.AreEqual('Outbound', Data.TextValue(Data.HelpRow(false, 'Service.Document.PreviewPost', 1039), 'messageDirection'), 'Contract direction 1039.');
    end;

    [Test]
    procedure Scenario_81_DocPreview_Errors_NothingToPreview()
    begin
        // Story #81 clarification 4 | Time: none | Risk: the preview answers a code its errors chapter omits. Help stays English at 1039.
        CheckNothingToPreview(1033);
        CheckNothingToPreview(1039);
    end;

    local procedure CheckNothingToPreview(LanguageId: Integer)
    begin
        Assert.AreEqual(1, Data.HelpErrorCount('Service.Document.PreviewPost', 'NothingToPreview', 'produced no entries', LanguageId), 'The preview documents the code at ' + Format(LanguageId));
        Assert.AreEqual(0, Data.HelpErrorCount('Service.Document.Post', 'NothingToPreview', '', LanguageId), 'Post does not list it at ' + Format(LanguageId));
        Assert.AreEqual(0, Data.HelpErrorCount('Service.Invoice.GetShipmentLines', 'NothingToPreview', '', LanguageId), 'Shipment collection does not list it at ' + Format(LanguageId));
    end;

    local procedure CheckContract(TypeName: Text; LanguageId: Integer)
    var
        Request: JsonObject;
        Names: JsonArray;
        Response: JsonObject;
        Contract: JsonObject;
        Token: JsonToken;
        Chapter: Text;
        Serialized: Text;
        Forbidden: Text;
        Own: Text;
    begin
        Names.Add(TypeName);
        Request.Add('messageTypes', Names);
        // Queued path: Dispatcher.EnqueueAndProcess honours the explicit processing language (story #58 AC06).
        Response := Data.Invoke("Message Type ori"::"Help.Implementation.Get", Request, '', LanguageId, false);
        Response.WriteTo(Serialized);
        Response.Get('result', Token);
        Token.AsArray().Get(0, Token);
        Contract := Token.AsObject();
        foreach Chapter in 'envelope|target|parameters|response|errors|effect|related|workflow|examples|overview|notes'.Split('|') do
            Assert.IsTrue(Contract.Contains(Chapter), 'Missing contract chapter: ' + Chapter);
        Contract.Get('effect', Token);
        case TypeName of
            'Service.Document.Post': Assert.AreEqual('irreversible', Data.TextValue(Token.AsObject(), 'effect'), 'Effect.');
            'Service.Document.PreviewPost': Assert.AreEqual('read', Data.TextValue(Token.AsObject(), 'effect'), 'Effect.');
            else Assert.AreEqual('write', Data.TextValue(Token.AsObject(), 'effect'), 'Effect.');
        end;
        foreach Chapter in 'PermissionDenied|PreconditionFailed|RecordNotFound|ConflictingIdentifiers|InvalidParameterFormat'.Split('|') do
            Assert.IsTrue(Serialized.Contains(Chapter), 'Help names ' + Chapter);
        // Only the chapters this app writes; Foundation's own wrapper text is not part of this help.
        foreach Chapter in 'target|parameters|response|errors|effect|related|examples|overview|notes'.Split('|') do begin
            Contract.Get(Chapter, Token);
            Token.WriteTo(Own);
            foreach Forbidden in 'message type|Codeunit|codeunit|Service-Post|Svc Doc'.Split('|') do
                Assert.IsFalse(Own.Contains(Forbidden), 'Help chapter ' + Chapter + ' must not name ' + Forbidden);
        end;
    end;

    local procedure CheckCatalogue(MessageType: Enum "Message Type ori"; EnglishKeyword: Text; IcelandicKeyword: Text)
    var
        Discovery: Interface "Msg Discovery ori";
        Implementation: Interface "Msg Interface ori";
        English: Text;
        Icelandic: Text;
        EnglishDescription: Text;
        IcelandicDescription: Text;
        PreviousLanguage: Integer;
    begin
        PreviousLanguage := GlobalLanguage();
        Discovery := MessageType;
        Implementation := MessageType;
        GlobalLanguage(1033);
        English := Discovery.GetKeywords();
        EnglishDescription := Implementation.GetDescription();
        GlobalLanguage(1039);
        Icelandic := Discovery.GetKeywords();
        IcelandicDescription := Implementation.GetDescription();
        GlobalLanguage(PreviousLanguage);
        Assert.IsTrue(English.Contains(EnglishKeyword), 'English keyword.');
        Assert.IsTrue(Icelandic.Contains(IcelandicKeyword), 'Icelandic keyword: ' + Icelandic);
        Assert.AreNotEqual(EnglishDescription, IcelandicDescription, 'The description is translated.');
    end;
}
