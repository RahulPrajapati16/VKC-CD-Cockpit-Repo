@EndUserText.label: 'Credit Note Posting Parameters'
define abstract entity ZA_CD_POST_PARAM
{
  @EndUserText.label: 'Posting Date'
  PostingDate      : abap.dats;
  @EndUserText.label: 'Document Header Text'
  HeaderText       : abap.char(25);
  @EndUserText.label: 'Selected Keys JSON'
  SelectedKeysJson : abap.string;
}
