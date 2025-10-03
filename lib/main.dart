import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:file_picker/file_picker.dart';

void main() {
  runApp(ChatBotApp());
}

class ChatBotApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: ChatScreen(),
    );
  }
}

class ChatScreen extends StatefulWidget {
  @override
  _ChatScreenState createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  List<Map<String, dynamic>> _messages = [];
  bool _loading = false;

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  /// Scroll to bottom when new messages appear
  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  /// Send text message
  Future<void> sendMessage() async {
    final msg = _controller.text.trim();
    if (msg.isEmpty) return;

    setState(() {
      _messages.add({"sender": "user", "text": msg, "type": "text"});
      _loading = true;
    });

    _controller.clear();
    _scrollToBottom();

    try {
      // Replace with your API
      final response = await http.post(
        // Uri.parse("http://10.0.2.2:8000/chat/"),//for emulator
        Uri.parse(
            "http://127.0.0.1:8000/chat/"), //for web // Replace with your API
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({"message": msg}),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _messages.add({
            "sender": "bot",
            "text": data["response"] ?? "No response",
            "type": "text"
          });
        });
      } else {
        setState(() {
          _messages.add({
            "sender": "bot",
            "text": "Error: ${response.statusCode}",
            "type": "text"
          });
        });
      }
    } catch (e) {
      setState(() {
        _messages
            .add({"sender": "bot", "text": "⚠️ Error: $e", "type": "text"});
      });
    }

    _scrollToBottom();
    setState(() => _loading = false);
  }

  /// Pick and upload file (image/doc)
  Future<void> _pickAttachment() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      allowMultiple: false,
      type: FileType.any,
    );

    if (result != null && result.files.single.path != null) {
      String filePath = result.files.single.path!;
      String fileName = result.files.single.name;

      // Show in chat immediately
      setState(() {
        _messages.add({"sender": "user", "text": filePath, "type": "file"});
      });
      _scrollToBottom();

      try {
        var request = http.MultipartRequest(
          "POST",
          // Uri.parse("http://10.0.2.2:8000/upload/"), //for emulator
          Uri.parse(
              "http://127.0.0.1:8000/upload/"), //for web http://127.0.0.1:8000
        );
        request.files.add(await http.MultipartFile.fromPath("file", filePath));
        var response = await request.send();

        if (response.statusCode == 200) {
          setState(() {
            _messages.add({
              "sender": "bot",
              "text": "✅ File uploaded: $fileName",
              "type": "text"
            });
          });
        } else {
          setState(() {
            _messages.add(
                {"sender": "bot", "text": "❌ Upload failed", "type": "text"});
          });
        }
      } catch (e) {
        setState(() {
          _messages.add(
              {"sender": "bot", "text": "⚠️ Upload error: $e", "type": "text"});
        });
      }

      _scrollToBottom();
    }
  }

  /// Message bubble UI
  Widget _buildMessage(Map<String, dynamic> message) {
    final isUser = message["sender"] == "user";
    final type = message["type"];
    final text = message["text"];

    Widget msgWidget;

    if (type == "file" &&
        (text.endsWith(".png") ||
            text.endsWith(".jpg") ||
            text.endsWith(".jpeg"))) {
      msgWidget =
          Image.file(File(text), height: 150, width: 150, fit: BoxFit.cover);
    } else if (type == "file") {
      msgWidget =
          Text("📎 ${text.split('/').last}", style: TextStyle(fontSize: 16));
    } else {
      msgWidget = Text(text, style: TextStyle(fontSize: 16));
    }

    return Row(
      mainAxisAlignment:
          isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!isUser)
          CircleAvatar(
            backgroundColor: Colors.amber,
            child: Icon(Icons.smart_toy, color: Colors.green, size: 18),
            radius: 16,
          ),
        Flexible(
          child: Container(
            margin: EdgeInsets.symmetric(vertical: 4, horizontal: 8),
            padding: EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: isUser ? Colors.blue[200] : Colors.grey[300],
              borderRadius: BorderRadius.circular(12),
            ),
            child: msgWidget,
          ),
        ),
        if (isUser)
          CircleAvatar(
            backgroundColor: Colors.blue,
            child: Icon(Icons.person, color: Colors.white, size: 18),
            radius: 16,
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("ChatBot AI")),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              itemCount: _messages.length + (_loading ? 1 : 0),
              itemBuilder: (context, index) {
                if (_loading && index == _messages.length) {
                  _scrollToBottom();
                  return Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: EdgeInsets.all(8),
                      child: Text("Bot is typing...",
                          style: TextStyle(
                              fontStyle: FontStyle.italic, color: Colors.grey)),
                    ),
                  );
                }
                return _buildMessage(_messages[index]);
              },
            ),
          ),
          Container(
            padding: EdgeInsets.all(8),
            child: Row(
              children: [
                IconButton(
                  icon: Icon(Icons.attach_file, color: Colors.blue),
                  onPressed: _pickAttachment,
                ),
                Expanded(
                  child: TextField(
                    controller: _controller,
                    onSubmitted: (value) => sendMessage(),
                    decoration: InputDecoration(
                      hintText: "Type a message...",
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    ),
                  ),
                ),
                SizedBox(width: 8),
                CircleAvatar(
                  backgroundColor: Colors.blue,
                  child: IconButton(
                    icon: Icon(Icons.send, color: Colors.white),
                    onPressed: sendMessage,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
