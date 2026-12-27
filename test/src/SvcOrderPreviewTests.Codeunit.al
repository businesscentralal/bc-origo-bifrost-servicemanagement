namespace Origo.Bifrost.ServiceManagement.Test;

using Microsoft.Foundation.NoSeries;
using Microsoft.Service.Document;
using Microsoft.Service.Ledger;
using Microsoft.Service.Setup;
using Origo.Bifrost;
using System.TestLibraries.Utilities;

/// <summary>Proves Service.Order.PreviewPost shows the entries Post would create and changes nothing.</summary>
codeunit 97741 "Svc Order Preview Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Data: Codeunit "Svc Test Data ori";
        PostData: Codeunit "Svc Post Data ori";
        Assert: Codeunit "Library Assert";

    [Test]
    procedure Scenario_AC11_Preview_MatchesPost_AndChangesNothing()
    var
        Header: Record "Service Header";
        Setup: Record "Service Mgt. Setup";
        NoSeries: Codeunit "No. Series";
        Counts: Dictionary of [Integer, Integer];
        Preview: JsonObject;
        Posted: JsonObject;
        OrderNo: Code[20];
        PreviewCount: Integer;
        ShipmentNextNo: Code[20];
        InvoiceNextNo: Code[20];
    begin
        PostData.CreateOrder(Header);
        OrderNo := Header."No.";
        Commit();
        Setup.Get();
        ShipmentNextNo := NoSeries.PeekNextNo(Setup."Posted Service Shipment Nos.", Header."Posting Date");
        InvoiceNextNo := NoSeries.PeekNextNo(Setup."Posted Service Invoice Nos.", Header."Posting Date");
        Preview := PostData.Preview(OrderNo, 'true', '', 'true', 1033);
        PostData.AssertSuccess(Preview);
        Assert.IsTrue(PostData.BooleanValue(Preview, 'rollback'), 'The preview rolls back.');
        PreviewCount := PostData.IntegerValue(Preview, 'entryCount');
        Assert.IsTrue(PreviewCount > 0, 'The preview captures entries.');
        Assert.AreEqual(0, PostData.PostedShipments(OrderNo) + PostData.PostedInvoices(OrderNo), 'The preview leaves no posted document.');
        Assert.AreEqual(ShipmentNextNo, NoSeries.PeekNextNo(Setup."Posted Service Shipment Nos.", Header."Posting Date"), 'Preview consumes no shipment number.');
        Assert.AreEqual(InvoiceNextNo, NoSeries.PeekNextNo(Setup."Posted Service Invoice Nos.", Header."Posting Date"), 'Preview consumes no invoice number.');
        CaptureTableCounts(Preview, Counts);
        Posted := PostData.Post(OrderNo, 'true', '', 'true', 1, 1033);
        PostData.AssertSuccess(Posted);
        Assert.AreEqual(1, PostData.PostedInvoices(OrderNo), 'Post then creates the invoice.');
        ComparePostedCounts(Preview, Counts);
    end;

    [Test]
    procedure Scenario_AC07_OrderPreview_RollsBack()
    begin
        // Story #58 AC07-AC10 | Time: none | Risk: a read-typed preview commits or consumes numbers.
        CheckPreviewReadOnly(1033);
        CheckPreviewReadOnly(1039);
    end;

    local procedure CheckPreviewReadOnly(LanguageId: Integer)
    var
        Header: Record "Service Header";
        Setup: Record "Service Mgt. Setup";
        NoSeries: Codeunit "No. Series";
        Preview: JsonObject;
        OrderNo: Code[20];
        ShipmentNextNo: Code[20];
        InvoiceNextNo: Code[20];
    begin
        PostData.CreateOrder(Header);
        OrderNo := Header."No.";
        Commit();
        Setup.Get();
        ShipmentNextNo := NoSeries.PeekNextNo(Setup."Posted Service Shipment Nos.", Header."Posting Date");
        InvoiceNextNo := NoSeries.PeekNextNo(Setup."Posted Service Invoice Nos.", Header."Posting Date");
        Preview := PostData.Preview(OrderNo, 'true', '', 'true', LanguageId);
        PostData.AssertSuccess(Preview);
        Assert.IsTrue(PostData.BooleanValue(Preview, 'rollback'), 'AC07 rollback true.');
        Assert.AreEqual(0, PostData.PostedShipments(OrderNo), 'AC08 no posted shipment.');
        Assert.AreEqual(0, PostData.PostedInvoices(OrderNo), 'AC08 no posted invoice.');
        Assert.AreEqual(ShipmentNextNo, NoSeries.PeekNextNo(Setup."Posted Service Shipment Nos.", Header."Posting Date"), 'AC09 shipment number unchanged.');
        Assert.AreEqual(InvoiceNextNo, NoSeries.PeekNextNo(Setup."Posted Service Invoice Nos.", Header."Posting Date"), 'AC10 invoice number unchanged.');
    end;

    [Test]
    procedure Scenario_AC11_OmitCommit_PreconditionFailed()
    var
        Header: Record "Service Header";
        Response: JsonObject;
    begin
        PostData.CreateOrder(Header);
        Commit();
        Response := Data.Invoke("Message Type ori"::"Service.Order.PreviewPost", PostData.Build(Header."No.", 'true', '', 'true', 0), '', 1033, true);
        Data.AssertRefusal(Response, 'PreconditionFailed');
    end;

    [Test]
    procedure Scenario_81_ShipConsume_NoConsumeQuantity_NothingToPreview_AndPostPostsNothing()
    begin
        // Story #81 AC2, AC3 | Time: none | Risk: the preview says nothing would be posted while Post ships the order.
        CheckNothingPosted(1, 'true', 'NothingToPreview', 'BusinessCentralError', 1033);
        CheckNothingPosted(1, 'true', 'NothingToPreview', 'BusinessCentralError', 1039);
    end;

    [Test]
    procedure Scenario_81_AllQuantitiesZero_PreconditionFailed()
    begin
        // Story #81 AC2, #7 AC06 | Time: none | Risk: the quantity pre-check is relabelled as a preview outcome.
        CheckNothingPosted(0, 'true', 'PreconditionFailed', 'PreconditionFailed', 1033);
        CheckNothingPosted(0, '', 'PreconditionFailed', 'PreconditionFailed', 1039);
    end;

    [Test]
    procedure Scenario_86_NothingToPost_OwnText_PostAndPreview()
    begin
        // Issue #86 | Time: none | Risk: Microsoft's text is English in 1039 without Microsoft's Icelandic app.
        CheckNothingToPostText('There is nothing to post: no line on the order has a quantity for the chosen options.', 1033);
        CheckNothingToPostText('Ekkert er til að bóka: engin lína í pöntuninni er með magn fyrir valda kosti.', 1039);
    end;

    local procedure CheckNothingToPostText(Expected: Text; LanguageId: Integer)
    var
        Header: Record "Service Header";
    begin
        // All quantities zero with the default options.
        PostData.CreateOrder(Header);
        PostData.SetQuantities(Header, 0, 0, 0);
        AssertNothingToPost(PostData.Preview(Header."No.", '', '', '', LanguageId), Expected);
        AssertNothingToPost(PostData.Post(Header."No.", '', '', '', 1, LanguageId), Expected);

        // Lines have a quantity to ship, but invoice alone has nothing shipped to work on.
        Clear(Header);
        PostData.CreateOrder(Header);
        Commit();
        AssertNothingToPost(PostData.Preview(Header."No.", '', '', 'true', LanguageId), Expected);
        AssertNothingToPost(PostData.Post(Header."No.", '', '', 'true', 1, LanguageId), Expected);
    end;

    local procedure AssertNothingToPost(Response: JsonObject; Expected: Text)
    begin
        Data.AssertRefusal(Response, 'PreconditionFailed');
        Assert.AreEqual(Expected, Data.TextValue(Response, 'error'), 'The app answers with its own text.');
        Assert.AreEqual('lines', Data.TextValue(Response, 'parameter'), 'The refusal names the lines.');
    end;

    [Test]
    procedure Scenario_81_ShipOnly_SameQuantities_PreviewMatchesPost()
    var
        Header: Record "Service Header";
        Counts: Dictionary of [Integer, Integer];
        Preview: JsonObject;
    begin
        // Story #81 AC2, AC3 | Time: none | Risk: a productive order is forced to answer NothingToPreview.
        PostData.CreateOrder(Header);
        PostData.SetQuantities(Header, 1, 0, 0);
        Preview := PostData.Preview(Header."No.", 'true', '', '', 1033);
        PostData.AssertSuccess(Preview);
        Assert.IsTrue(PostData.IntegerValue(Preview, 'entryCount') > 0, 'Shipping creates entries.');
        Assert.AreEqual(0, PostData.PostedShipments(Header."No."), 'The preview leaves no shipment.');
        CaptureTableCounts(Preview, Counts);
        PostData.AssertSuccess(PostData.Post(Header."No.", 'true', '', '', 1, 1033));
        Assert.AreEqual(1, PostData.PostedShipments(Header."No."), 'Post creates the shipment.');
        ComparePostedCounts(Preview, Counts);
    end;

    local procedure CheckNothingPosted(QtyToShip: Decimal; Consume: Text; PreviewCode: Text; PostCode: Text; LanguageId: Integer)
    var
        Header: Record "Service Header";
        Response: JsonObject;
        Before: Text;
    begin
        PostData.CreateOrder(Header);
        PostData.SetQuantities(Header, QtyToShip, 0, 0);
        Before := PostingState(Header);
        Response := PostData.Preview(Header."No.", 'true', Consume, '', LanguageId);
        Data.AssertRefusal(Response, PreviewCode);
        Assert.AreEqual(Before, PostingState(Header), 'The preview changes nothing.');
        Response := PostData.Post(Header."No.", 'true', Consume, '', 1, LanguageId);
        Assert.AreEqual('Error', Data.TextValue(Response, 'status'), 'Post agrees that there is nothing to post.');
        Assert.AreEqual(PostCode, Data.TextValue(Response, 'code'), 'Post code.');
        Assert.AreEqual(Before, PostingState(Header), 'Post creates no document, entry or number either.');
    end;

    /// <summary>Serializes the posted documents, service ledger size, next posting numbers and line quantities of the order.</summary>
    local procedure PostingState(Header: Record "Service Header") State: Text
    var
        Line: Record "Service Line";
        LedgerEntry: Record "Service Ledger Entry";
        Setup: Record "Service Mgt. Setup";
        NoSeries: Codeunit "No. Series";
    begin
        Setup.Get();
        State := Format(PostData.PostedShipments(Header."No.")) + '|' + Format(PostData.PostedInvoices(Header."No.")) + '|' + Format(LedgerEntry.Count())
            + '|' + NoSeries.PeekNextNo(Setup."Posted Service Shipment Nos.", Header."Posting Date")
            + '|' + NoSeries.PeekNextNo(Setup."Posted Service Invoice Nos.", Header."Posting Date");
        Line.SetRange("Document Type", Header."Document Type");
        Line.SetRange("Document No.", Header."No.");
        Line.FindSet();
        repeat
            State += '|' + Format(Line."Qty. to Ship", 0, 9) + ',' + Format(Line."Qty. to Consume", 0, 9) + ',' + Format(Line."Quantity Shipped", 0, 9) + ',' + Format(Line."Quantity Consumed", 0, 9);
        until Line.Next() = 0;
    end;

    [Test]
    procedure Scenario_AC18_Icelandic_PreviewSummary()
    var
        Header: Record "Service Header";
        Response: JsonObject;
        Serialized: Text;
    begin
        PostData.CreateOrder(Header);
        Commit();
        Response := PostData.Preview(Header."No.", 'true', '', 'true', 1039);
        PostData.AssertSuccess(Response);
        Response.WriteTo(Serialized);
        Assert.IsTrue(Serialized.Contains('Forskoðun'), 'The summary is Icelandic at 1039.');
    end;
    local procedure CaptureTableCounts(Preview: JsonObject; var Counts: Dictionary of [Integer, Integer])
    var
        TableRef: RecordRef;
        TablesToken: JsonToken;
        TableToken: JsonToken;
        TableIdToken: JsonToken;
        TableId: Integer;
    begin
        Preview.Get('preview', TablesToken);
        foreach TableToken in TablesToken.AsArray() do begin
            TableToken.AsObject().Get('tableId', TableIdToken);
            TableId := TableIdToken.AsValue().AsInteger();
            TableRef.Open(TableId);
            Counts.Add(TableId, TableRef.Count());
            TableRef.Close();
        end;
    end;

    local procedure ComparePostedCounts(Preview: JsonObject; Counts: Dictionary of [Integer, Integer])
    var
        TableRef: RecordRef;
        TablesToken: JsonToken;
        TableToken: JsonToken;
        ValueToken: JsonToken;
        TableId: Integer;
        ActualCount: Integer;
        Total: Integer;
    begin
        Preview.Get('preview', TablesToken);
        foreach TableToken in TablesToken.AsArray() do begin
            TableToken.AsObject().Get('tableId', ValueToken);
            TableId := ValueToken.AsValue().AsInteger();
            TableRef.Open(TableId);
            ActualCount := TableRef.Count() - Counts.Get(TableId);
            TableRef.Close();
            TableToken.AsObject().Get('entryCount', ValueToken);
            Assert.AreEqual(ValueToken.AsValue().AsInteger(), ActualCount, 'Preview and native posting entry counts must agree for table ' + Format(TableId));
            Total += ActualCount;
        end;
        Assert.AreEqual(PostData.IntegerValue(Preview, 'entryCount'), Total, 'The preview total equals the entries actually posted.');
    end;

}
