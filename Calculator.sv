module Calculator
(
	input  logic clk,
	input  logic [1:0] KEY,  
	input  logic [3:0] row,
	output logic [3:0] col,
	output logic [9:8] LEDR,
	output logic [7:0] SEG,
	output logic [3:0] DIGIT
);

	logic asyncReset;
	logic clearEntry;
	
	assign asyncReset = ~KEY[0];
	assign clearEntry = ~KEY[1];
    
	logic [7:0] iuLEDR;
	logic [3:0] iuKeypadValue;
	logic       iuKeypadTrig;
	
	logic cuReset, cuLoadA, cuLoadB, cuAddSub, cuLoadR, cuIUAU;
	
	logic [7:0] auResult;
	logic [3:0] auCcout;
	
	logic [6:0] HEX0int, HEX1int, HEX2int, HEX3int;
    
	typedef enum logic [2:0] 
	{
		S0 = 3'b000,
		S1 = 3'b001, 
		S2 = 3'b010,
		S3 = 3'b011,
		S4 = 3'b100
	} stateType;
    
	logic isS0, isS1, isS2, isS3, isS4;
	
	assign isS0 = (~cuReset && cuLoadA && cuLoadB && cuLoadR && ~cuIUAU);
	assign isS1 = (cuReset && ~cuLoadA && cuLoadB && cuLoadR && ~cuIUAU);
	assign isS2 = (cuReset && cuLoadA && cuLoadB && cuLoadR && ~cuIUAU);
	assign isS3 = (cuReset && cuLoadA && ~cuLoadB && cuLoadR && ~cuIUAU);
	assign isS4 = (cuReset && cuLoadA && cuLoadB && ~cuLoadR && cuIUAU);
    
	logic prevS1, prevS2, prevS3;
	
	always_ff @(posedge clk or posedge asyncReset)
		begin
			if (asyncReset) 
				begin
					prevS1 <= 1'b0;
					prevS2 <= 1'b0;
					prevS3 <= 1'b0;
				end 
			else 
				begin
					prevS1 <= isS1;
					prevS2 <= isS2;
					prevS3 <= isS3;
				end
		end
    
	logic transS1toS2;
	logic transS3toS4;
	
	assign transS1toS2 = prevS1 && isS2;
	assign transS3toS4 = prevS3 && isS4;
	
	logic iuResetPulse;
	logic clearEntryPulse;
    
	logic clearEntryPrev;
	
	always_ff @(posedge clk or posedge asyncReset)
		begin
			if (asyncReset)
				clearEntryPrev <= 1'b0;
			else
				clearEntryPrev <= clearEntry;
		end
		
	assign clearEntryPulse = clearEntry && !clearEntryPrev;
	assign iuResetPulse = transS1toS2 || (clearEntryPulse && (isS1 || isS3));
	
	logic iuResetN;
	
	assign iuResetN = ~(asyncReset || iuResetPulse);
    
	logic [7:0] aCaptured, bCaptured;
	
	always_ff @(posedge clk or posedge asyncReset)
		begin
			if (asyncReset) 
				begin
					aCaptured <= 8'b0;
				end 
			else if (isS1) 
				begin
					aCaptured <= iuLEDR;
				end
		end
    
	always_ff @(posedge clk or posedge asyncReset) 
		begin
			if (asyncReset) 
				begin
					bCaptured <= 8'b0;
				end 
			else if (isS3) 
				begin
					bCaptured <= iuLEDR;
				end
		end
    
	logic inAEnable, inBEnable, outEnable;
    
	always_ff @(posedge clk or posedge asyncReset) 
		begin
			if (asyncReset) 
				begin
					inAEnable <= 1'b0;
					inBEnable <= 1'b0;
					outEnable <= 1'b0;
				end 
			else 
				begin
					inAEnable <= transS1toS2;
					inBEnable <= transS3toS4;
					outEnable <= isS4;
				end
		end
		
	InputUnit InputUnit
	(
		.clk(clk),
		.resetN(iuResetN),
		.row(row),
		.col(col),
		.LEDR(iuLEDR),
		.keypadOut(iuKeypadValue),
		.trigOut(iuKeypadTrig)
	);
	
	controlUnit controlUnit
	(
		.clock(clk),
		.asyncReset(asyncReset),
		.trig(iuKeypadTrig),
		.value(iuKeypadValue),
		.reset(cuReset),
		.loadA(cuLoadA),
		.loadB(cuLoadB),
		.addSub(cuAddSub),
		.loadR(cuLoadR),
		.IUAU(cuIUAU)
	);
    
	logic [7:0] auInput;
	assign auInput = inAEnable ? aCaptured : inBEnable ? bCaptured : 8'b0;
    
	AU8 AU8
	(
		.X(auInput),
		.clk(clk),
		.InA(inAEnable),
		.InB(inBEnable),
		.Out(outEnable),
		.Clear(asyncReset),
		.Add_Subtract(cuAddSub),
		.Rout(auResult),
		.Ccout(auCcout)
	);
    
	logic [7:0] displayData;
	assign displayData = cuIUAU ? auResult : iuLEDR;
	
	outputUnit outputUnit
	(
		.SW(displayData),
		.HEX0(HEX0int),
		.HEX1(HEX1int),
		.HEX2(HEX2int),
		.HEX3(HEX3int)
	);
		
	logic [27:0] digitData;
	
	assign digitData = {HEX3int, HEX2int, HEX1int, HEX0int};
	
	M7SD #
	(
		.numbers(4),
		.rate(1000),
		.freq(50_000_000)
	) 
	
	hexboard_display 
	(
		.clk(clk),
		.reset(asyncReset),
		.digitData(digitData),
		.segOut(SEG),
		.digitSelect(DIGIT)
	);
	
	assign LEDR[8] = auCcout[1];
	assign LEDR[9] = auCcout[2];	
	
endmodule
