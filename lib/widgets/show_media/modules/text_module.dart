import 'package:flutter/material.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:pulsign_app/model/show_media/config/text_model.dart';
import 'package:pulsign_app/utils/font_utils.dart';
import 'package:pulsign_app/utils/html_style_utils.dart';

class TextModule extends StatelessWidget {
  final TextModel data;

  const TextModule({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: data.bgColor,
      width: double.infinity,
      height: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 48, vertical: 40),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (data.title.isNotEmpty)
            Padding(
              padding: EdgeInsets.only(
                bottom: data.content.isNotEmpty ? 20 : 0,
              ),
              child: Text(
                data.title,
                style: FontUtils.getTextStyle(
                  data.fontFamily,
                  color: data.textColor,
                  fontSize: 55,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          if (data.content.isNotEmpty)
            Html(
              data: data.content,
              style: HtmlStyleUtils.buildTextStyles(
                textColor: data.textColor,
                fontSize: 38,
                fontFamily: data.fontFamily,
              ),
            ),
        ],
      ),
    );
  }
}
